#!/usr/local/bin/python3.12
"""Ventana de clima independiente de Quantum Shell."""

import json
import math
import os
import sys
from datetime import datetime, timedelta
from pathlib import Path

try:
    from PyQt6.QtCore import QObject, QUrl, QUrlQuery, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication
    from PyQt6.QtNetwork import QNetworkAccessManager, QNetworkReply, QNetworkRequest
    from PyQt6.QtQml import QQmlApplicationEngine
except ImportError as error:
    raise SystemExit("Clima requiere Python 3 con PyQt6 y Qt Quick.") from error


FORECAST = "https://api.open-meteo.com/v1/forecast"
GEOCODING = "https://geocoding-api.open-meteo.com/v1/search"
DEFAULT_CITY = {"name": "Buenos Aires", "country": "Argentina", "latitude": -34.61, "longitude": -58.38}
MONTHS = ("enero", "febrero", "marzo", "abril", "mayo", "junio",
          "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre")
DAYS = ("Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom")
WEATHER = {
    0: ("Despejado", "clear_day"), 1: ("Mayormente despejado", "partly_cloudy_day"),
    2: ("Parcialmente nublado", "partly_cloudy_day"), 3: ("Nublado", "cloud"),
    45: ("Niebla", "foggy"), 48: ("Niebla con escarcha", "foggy"),
    51: ("Llovizna leve", "rainy"), 53: ("Llovizna", "rainy"), 55: ("Llovizna intensa", "rainy"),
    56: ("Llovizna helada", "rainy"), 57: ("Llovizna helada intensa", "rainy"),
    61: ("Lluvia leve", "rainy"), 63: ("Lluvia", "rainy"), 65: ("Lluvia fuerte", "rainy"),
    66: ("Lluvia helada", "rainy"), 67: ("Lluvia helada fuerte", "rainy"),
    71: ("Nevada leve", "weather_snowy"), 73: ("Nevada", "weather_snowy"), 75: ("Nevada fuerte", "weather_snowy"),
    77: ("Nieve granulada", "weather_snowy"), 80: ("Chaparrones leves", "rainy"),
    81: ("Chaparrones", "rainy"), 82: ("Chaparrones fuertes", "rainy"),
    85: ("Chubascos de nieve", "weather_snowy"), 86: ("Chubascos fuertes de nieve", "weather_snowy"),
    95: ("Tormenta eléctrica", "thunderstorm"), 96: ("Tormenta con granizo", "thunderstorm"),
    97: ("Tormenta fuerte", "thunderstorm"), 99: ("Tormenta con granizo intenso", "thunderstorm"),
}


def numeric(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def number(value, suffix):
    return f"{round(value)}{suffix}" if numeric(value) else "—"


def describe(code, day=True):
    title, icon = WEATHER.get(code, ("Condición sin datos", "cloud"))
    return title, "clear_night" if not day and code in (0, 1) else icon


def region(city):
    parts = [city.get("admin1"), city.get("country")]
    return " · ".join(dict.fromkeys(p for p in parts if p and p != city["name"]))


def demo():
    start = datetime.now().replace(hour=14, minute=0, second=0, microsecond=0)
    current = {
        "time": start.isoformat(timespec="minutes"), "temperature_2m": 24, "relative_humidity_2m": 68,
        "apparent_temperature": 26, "wind_speed_10m": 13, "weather_code": 2, "is_day": 1,
    }
    hours = [
        {"time": (start + timedelta(hours=index)).isoformat(timespec="minutes"), "temperature": value,
         "code": 2 if index < 7 else 3, "rain": 5 if index < 5 else 15, "day": index < 6}
        for index, value in enumerate([24, 25, 26, 26, 25, 24, 23, 21, 20, 19, 19, 18])
    ]
    days = [
        {"time": (start + timedelta(days=index)).date().isoformat(),
         "code": code, "min": low, "max": high, "rain": rain}
        for index, (code, low, high, rain) in enumerate([
            (2, 17, 26, 15), (3, 18, 28, 25), (80, 19, 27, 65), (95, 18, 25, 75),
            (2, 17, 26, 25), (1, 17, 29, 10), (0, 19, 30, 5),
        ])
    ]
    return {"city": {"name": "Buenos Aires", "country": "Argentina"}, "demo": True,
            "current": current, "hours": hours, "days": days}


def row(series, index, fields):
    result = {}
    for key, column in fields.items():
        values = series.get(column)
        result[key] = values[index] if isinstance(values, list) and index < len(values) else None
    return result


def from_service(city, data):
    current, hourly, daily = (data[name] for name in ("current", "hourly", "daily"))
    if not numeric(current.get("temperature_2m")):
        raise ValueError("Temperatura ausente")
    datetime.fromisoformat(current["time"])
    hour_fields = {"time": "time", "temperature": "temperature_2m", "rain": "precipitation_probability",
                   "code": "weather_code", "day": "is_day"}
    day_fields = {"time": "time", "code": "weather_code", "min": "temperature_2m_min",
                  "max": "temperature_2m_max", "rain": "precipitation_probability_max"}
    hours = [
        row(hourly, index, hour_fields)
        for index, time in enumerate(hourly["time"]) if datetime.fromisoformat(time) >= datetime.fromisoformat(current["time"])
    ][:12]
    days = [row(daily, index, day_fields) for index in range(min(7, len(daily["time"])))]
    if not days or not hours:
        raise ValueError("Pronóstico incompleto")
    for day in days:
        datetime.fromisoformat(day["time"])
    return {"city": city, "demo": False, "current": current, "hours": hours, "days": days}


class Climate(QObject):
    changed = pyqtSignal()

    def __init__(self):
        super().__init__()
        self.network = QNetworkAccessManager(self)
        self.pending = None
        self.data = demo()
        self.results = []
        self.unit = "C"
        self.message = ""
        self.failed = False
        self.config_dir = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "quantum"
        self.city_file = self.config_dir / "clima-city.json"

    def initial_forecast(self):
        try:
            city = json.loads(self.city_file.read_text())
            if isinstance(city.get("name"), str) and numeric(city.get("latitude")) and numeric(city.get("longitude")):
                self.load(city)
                return
        except (OSError, ValueError, AttributeError):
            pass
        try:
            city_name = json.loads((self.config_dir / "settings.json").read_text()).get("lock", {}).get("city", "")
        except (OSError, ValueError, AttributeError):
            city_name = ""
        if isinstance(city_name, str) and city_name.strip():
            def consume(data):
                results = data.get("results", [])
                if not results:
                    raise ValueError("Ciudad sin resultados")
                self.load(results[0])
            self.send(GEOCODING, {"name": city_name, "count": 1, "language": "es"}, consume,
                      "No se pudo localizar la ciudad configurada. Buscá una ciudad para continuar.",
                      "Buscando la ciudad configurada…")
        else:
            self.load(DEFAULT_CITY)

    def temperature(self, value, with_unit=False):
        if self.unit == "F" and numeric(value):
            value = value * 1.8 + 32
        return number(value, "°" + self.unit if with_unit else "°")

    @pyqtProperty("QVariantMap", notify=changed)
    def state(self):
        current = self.data["current"]
        stamp = datetime.fromisoformat(current["time"])
        title, glyph = describe(current["weather_code"], current["is_day"])
        values = [v for day in self.data["days"] for v in (day["min"], day["max"]) if numeric(v)]
        low = min(values, default=0)
        scale = max(max(values, default=0) - low, 1)
        hours = []
        for hour in self.data["hours"]:
            label, icon = describe(hour["code"], hour["day"])
            hours.append({"time": hour["time"][11:16], "text": label, "glyph": icon,
                          "temperature": self.temperature(hour["temperature"]), "rain": number(hour["rain"], "%")})
        days = []
        for index, day in enumerate(self.data["days"]):
            label, icon = describe(day["code"])
            valid = numeric(day["min"]) and numeric(day["max"]) and day["max"] >= day["min"]
            days.append({"date": "Hoy" if not index else DAYS[datetime.fromisoformat(day["time"]).weekday()],
                         "text": label, "glyph": icon, "min": self.temperature(day["min"]), "max": self.temperature(day["max"]),
                         "offset": (day["min"] - low) / scale if valid else 0,
                         "length": (day["max"] - day["min"]) / scale if valid else 0})
        today = self.data["days"][0]
        city = self.data["city"]
        return {
            "city": city["name"], "region": region(city), "demo": self.data["demo"], "unit": self.unit,
            "glyph": glyph, "weather": title, "time": f"{stamp.day} de {MONTHS[stamp.month-1]} · {stamp:%H:%M} local",
            "temperature": self.temperature(current["temperature_2m"], True),
            "range": f"Mín {self.temperature(today['min'])} · Máx {self.temperature(today['max'])}",
            "metrics": [
                {"title": "Sensación térmica", "value": self.temperature(current.get("apparent_temperature"), True)},
                {"title": "Humedad", "value": number(current.get("relative_humidity_2m"), "%")},
                {"title": "Viento", "value": number(current.get("wind_speed_10m"), " km/h")},
                {"title": "Prob. de lluvia hoy", "value": number(today["rain"], "%")},
            ],
            "hours": hours, "days": days, "results": [{"name": p["name"], "region": region(p)} for p in self.results],
            "busy": self.pending is not None, "message": self.message, "failed": self.failed,
        }

    def cancel(self):
        if self.pending is not None:
            request, self.pending = self.pending, None
            request.abort()

    def send(self, endpoint, params, consume, failure, message):
        self.cancel()
        url = QUrl(endpoint)
        query = QUrlQuery()
        for key, value in params.items():
            query.addQueryItem(key, str(value))
        url.setQuery(query)
        request = QNetworkRequest(url)
        request.setTransferTimeout(12000)
        reply = self.network.get(request)
        self.pending = reply
        self.message = message
        self.failed = False
        self.changed.emit()

        def finish():
            try:
                if self.pending is not reply:
                    return
                self.pending = None
                try:
                    if reply.error() != QNetworkReply.NetworkError.NoError:
                        raise ValueError(reply.errorString())
                    consume(json.loads(bytes(reply.readAll())))
                except (AttributeError, ValueError, KeyError, TypeError):
                    self.message = failure
                    self.failed = True
                self.changed.emit()
            finally:
                reply.deleteLater()

        reply.finished.connect(finish)

    @pyqtSlot(str)
    def search(self, name):
        name = name.strip()
        if len(name) < 2:
            self.message = "Escribí al menos dos caracteres."
            self.failed = True
            self.changed.emit()
            return
        self.results = []

        def consume(data):
            self.results = [
                place for place in data.get("results", [])
                if isinstance(place.get("name"), str) and numeric(place.get("latitude")) and numeric(place.get("longitude"))
            ]
            self.message = "" if self.results else "No encontramos esa ciudad. Probá con otro nombre o código postal."
            self.failed = not self.results

        self.send(GEOCODING, {"name": name, "count": 7, "language": "es"}, consume,
                  "No se pudo completar la búsqueda. Revisá la conexión e intentá de nuevo.", "Buscando ciudades…")

    def load(self, city):
        def consume(data):
            self.data = from_service(city, data)
            self.results = []
            self.message = f"Pronóstico cargado para {city['name']}."
            try:
                self.config_dir.mkdir(parents=True, exist_ok=True)
                pending = self.city_file.with_suffix(".new")
                pending.write_text(json.dumps(city, ensure_ascii=False))
                pending.replace(self.city_file)
            except OSError:
                pass

        self.send(FORECAST, {
            "latitude": city["latitude"], "longitude": city["longitude"],
            "current": "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m",
            "hourly": "temperature_2m,precipitation_probability,weather_code,is_day",
            "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max",
            "forecast_days": 7, "timezone": "auto",
        }, consume, f"No se pudo cargar el pronóstico de {city['name']}. Revisá la conexión e intentá de nuevo.",
            f"Cargando pronóstico para {city['name']}…")

    @pyqtSlot(int)
    def pick(self, index):
        if 0 <= index < len(self.results):
            self.load(self.results[index])

    @pyqtSlot()
    def refresh(self):
        if self.data["demo"]:
            self.initial_forecast()
        else:
            self.load(self.data["city"])

    @pyqtSlot()
    def reset(self):
        self.cancel()
        self.data = demo()
        self.results = []
        self.message = ""
        self.failed = False
        self.changed.emit()

    @pyqtSlot(str)
    def setUnit(self, unit):
        if unit in ("C", "F") and unit != self.unit:
            self.unit = unit
            self.changed.emit()


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Clima")
    app.setDesktopFileName("quantum-clima")
    engine = QQmlApplicationEngine()
    climate = Climate()
    base = Path(__file__).resolve().parent
    wallpaper = (base.parents[2] / "assets/materium/cordillera.jpg")
    engine.rootContext().setContextProperty("climate", climate)
    engine.rootContext().setContextProperty("wallpaper", QUrl.fromLocalFile(str(wallpaper)))
    engine.load(QUrl.fromLocalFile(str(base / "Clima.qml")))
    if not engine.rootObjects():
        raise SystemExit("No se pudo abrir la ventana de Clima.")
    climate.initial_forecast()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
