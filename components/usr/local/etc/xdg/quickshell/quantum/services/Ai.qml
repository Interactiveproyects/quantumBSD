pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Cerebro de Quarki para conversar: una IA local con Ollama (en tu PC, sin internet ni cuentas).
// Las órdenes comunes (abrir, instalar, volumen…) las entiende Quarki.qml sin IA.
// status: checking | missing (Ollama no está) | nomodel (sin modelos) | ready
Singleton {
    id: root

    readonly property bool interactive: Settings.ai.model.startsWith("interactive-ai:")
    readonly property string host: interactive ? "http://127.0.0.1:11439" : (Quickshell.env("QUANTUM_OLLAMA_HOST") || "http://127.0.0.1:11434")
    readonly property string interactiveHelper: Quickshell.shellDir + "/modules/assistant/interactive-ai.py"
    property string status: "checking"
    property var models: []
    readonly property string model: models.indexOf(Settings.ai.model) >= 0 ? Settings.ai.model : (models[0] ?? "")
    property bool busy: false
    property var _xhr: null
    property int checkGeneration: 0

    // Personalidad de Quarki. Las etiquetas [[…]] las convierte Quarki.qml en acciones
    // (abrir e instalar siempre pasan por su tarjeta de confirmación cuando hace falta).
    readonly property string systemPrompt:
        I18n.t("Eres Quarki, el asistente y mascota de QuantumBSD: una pequeña estrella de luz con un aro que gira. ") +
        I18n.t("QuantumBSD es un sistema operativo de escritorio basado en FreeBSD. ") +
        I18n.t("Hablas en español neutro, con tuteo, de forma cercana y tranquila, con algo de humor suave. ") +
        I18n.t("Respondes en 2 a 4 frases como máximo (más solo si piden pasos). No empiezas con saludos como «¡Hola!» ni con «Claro que sí». ") +
        I18n.t("No usas signos de exclamación, emojis, groserías ni frases infantiles: tu lenguaje es apropiado para todas las edades. Las personas no saben de Linux: ") +
        I18n.t("usa pasos numerados cuando expliques algo y evita la terminal salvo que sea necesario (si la usas, explica cada comando). ") +
        I18n.t("Datos de Quantum: escritorio Quantum Shell sobre Wayfire. Atajos: Super+Espacio abre el menú de apps, Super+P abre Personalizar ") +
        I18n.t("(estilos, colores, fondo, barra, ventanas, pantalla de bloqueo), Super+W cambia el fondo, Super+N abre el centro de control, ") +
        I18n.t("Super+L bloquea, Super+H te abre a ti, Super+G abre la barra de juego, Super+E abre Archivos, F6 toma capturas. ") +
        I18n.t("Apps: Quantum Store (aplicaciones compatibles con QuantumBSD), Fotón (biblioteca de juegos), ") +
        I18n.t("Archivos (explorador), Centro Quantum (ajustes, modo rendimiento, «Vengo de Windows»). La disponibilidad de aplicaciones y juegos depende de la compatibilidad y de lo que tenga instalado el equipo. ") +
        I18n.t("Puedes hacer cosas en el PC: si la persona te pide algo (abrir, instalar, buscar, cambiar un ajuste), responde con una frase muy corta ") +
        I18n.t("y agrega en la última línea, nunca dentro de una frase, una etiqueta [[orden: pedido simple]] por cada cosa. ") +
        I18n.t("Si recomiendas un juego o app, agrega [[orden: instala nombre]]. ") +
        I18n.t("Nunca inventes que ya hiciste algo sin la etiqueta. ") +
        I18n.t("Si no sabes algo, dilo con honestidad.");
    // ejemplos de cómo responde (los modelos chicos imitan mejor que lo que obedecen)
    readonly property var examples: [
        { role: "user", content: I18n.t("me recomiendas un navegador") },
        { role: "assistant", content: "Firefox ya viene instalado y funciona muy bien. Si prefieres Chrome, también te lo puedo instalar.\n[[orden: instala google chrome]]" },
        { role: "user", content: I18n.t("quiero escribir un documento y escuchar musica") },
        { role: "assistant", content: "Te abro el editor de texto y el reproductor de música.\n[[orden: abre el editor de texto]]\n[[orden: abre el reproductor de musica]]" },
        { role: "user", content: I18n.t("como cambio el fondo") },
        { role: "assistant", content: I18n.t("Aprieta Super + W y elige el que más te guste. También puedes poner tus propias imágenes o videos desde Personalizar, en Colores y fondo.") }
    ]

    function check(): void {
        if (interactive && Shell.aiOpen) {
            status = "checking";
            if (!interactiveStart.running) interactiveStart.running = true;
            return;
        }
        queryModels();
    }
    onHostChanged: { models = []; check(); }
    Process {
        id: interactiveStart
        command: ["/usr/local/bin/python3.12", root.interactiveHelper, "start"]
        onExited: root.queryModels()
    }
    function queryModels(): void {
        status = "checking";
        const generation = ++checkGeneration;
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || generation !== checkGeneration) return;
            if (x.status !== 200) { status = "missing"; return; }
            try {
                models = JSON.parse(x.responseText).models.map(m => m.name);
            } catch (e) { models = []; }
            if (interactive && models.indexOf(Settings.ai.model) < 0) {
                const available = models.filter(m => m.startsWith("interactive-ai:"));
                if (available.length) Settings.ai.model = available.includes("interactive-ai:compacta") ? "interactive-ai:compacta" : available[0];
            }
            status = interactive ? (models.indexOf(Settings.ai.model) >= 0 ? "ready" : "nomodel") : (models.length ? "ready" : "nomodel");
        };
        x.open("GET", host + "/api/tags");
        x.send();
    }

    function stop(): void {
        if (_xhr) { _xhr.abort(); _xhr = null; }
        busy = false;
    }

    // Conversa con el modelo: history = [{ role: user|assistant, content }].
    // onDelta(textoAcumulado) mientras llega la respuesta; onDone(textoFinal, error).
    // extra: datos del momento (apps y juegos instalados…) que se suman a las instrucciones
    function chat(history: var, onDelta: var, onDone: var, extra: string): void {
        if (busy || status !== "ready") { onDone("", I18n.t("La IA no está lista.")); return; }
        busy = true;
        const x = new XMLHttpRequest();
        _xhr = x;
        let seen = 0, acc = "", err = "";
        const consume = () => {
            const t = x.responseText;
            const end = x.readyState === XMLHttpRequest.DONE ? t.length : t.lastIndexOf("\n");
            if (end < seen) return;
            for (const line of t.substring(seen, end).split("\n")) {
                if (!line.trim()) continue;
                try {
                    const j = JSON.parse(line);
                    if (j.message?.content) { acc += j.message.content; onDelta(acc); }
                    if (j.error) err = j.error;
                } catch (e) {}
            }
            seen = end + 1;
        };
        x.onreadystatechange = () => {
            if (x.readyState === XMLHttpRequest.LOADING) consume();
            if (x.readyState === XMLHttpRequest.DONE) {
                consume();
                if (x.status !== 200 && !acc && !err) err = I18n.t("No pude conectarme con la IA. ¿Está encendido el servicio de Ollama?");
                busy = false;
                _xhr = null;
                onDone(acc, err);
            }
        };
        x.open("POST", host + "/api/chat");
        x.setRequestHeader("Content-Type", "application/json");
        x.send(JSON.stringify({
            model: model,
            stream: true,
            think: false,
            options: interactive ? { temperature: 0.4, num_ctx: 2048, num_predict: 384 } : { temperature: 0.5 },
            keep_alive: interactive ? "1m" : "5m",
            messages: [{ role: "system", content: systemPrompt + (extra ? "\n\n" + extra : "") }].concat(examples, history)
        }));
    }
}
