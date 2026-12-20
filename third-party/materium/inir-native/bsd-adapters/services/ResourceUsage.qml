pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Simple polled resource usage service with RAM, Swap, CPU usage, and temperatures.
 */
Singleton {
    id: root

    property bool _runningRequested: false
    property bool _initRequested: false
    // Who holds the poll, not how many: across a reload the old widget's release reached the new instance and
    // dropped the new widget's hold to zero, so every reading froze until something asked again.
    property var _holders: []
    property int _anonymousHolders: 0
    function _held(): bool {
        root._holders = root._holders.filter(holder => holder !== null && holder !== undefined);
        return root._holders.length > 0 || root._anonymousHolders > 0;
    }

    // Auto-stop polling when nothing requested it recently.
    // This prevents the service from running forever after briefly opening a panel.
    // Persistent consumers (bar, vertical bar) prevent auto-stop entirely.
    readonly property int _autoStopDelayMs: Config.options?.resources?.autoStopDelay ?? 15000
    readonly property int _diskUpdateIntervalMs: 30000
    // 0 + zero-guard avoids fake "100%" before first poll.
    property real memoryTotal: 0
    property real memoryFree: 0
    property real memoryUsed: memoryTotal - memoryFree
    property real memoryUsedPercentage: memoryTotal > 0 ? (memoryUsed / memoryTotal) : 0
    property real swapTotal: 0
    property real swapFree: 0
    property real swapUsed: swapTotal - swapFree
    property real swapUsedPercentage: swapTotal > 0 ? (swapUsed / swapTotal) : 0
    property real cpuUsage: 0
    property var previousCpuStats
    property var previousCpuCoreStats: ({})
    property list<real> cpuCoreUsage: []
    property real cpuFrequencyMhz: -1
    property real gpuUsage: 0
    property real gpuMemoryUsedGb: -1
    property real gpuMemoryTotalGb: -1
    property real gpuPower: -1
    property real gpuCoreClockMhz: -1
    property real gpuMemoryClockMhz: -1

    // Temperature properties (in Celsius)
    property int cpuTemp: 0
    property int gpuTemp: 0
    property int maxTemp: Math.max(cpuTemp, gpuTemp)
    property real tempPercentage: Math.min(maxTemp / 100, 1.0)  // Normalized to 100°C max
    property real gpuTempPercentage: Math.min(gpuTemp / 100, 1.0)  // Normalized to 100°C max
    property int tempWarningThreshold: 80  // Warning at 80°C

    // Disk usage (root partition)
    property real diskTotal: 1
    property real diskUsed: 0
    property real diskUsedPercentage: diskTotal > 0 ? diskUsed / diskTotal : 0

    property string maxAvailableMemoryString: kbToGbString(root.memoryTotal)
    property string maxAvailableSwapString: kbToGbString(root.swapTotal)
    property string maxAvailableCpuString: "--"
    property string maxAvailableGpuString: "100%"

    readonly property int historyLength: Config.options?.resources?.historyLength ?? 60
    property list<real> cpuUsageHistory: []
    property list<real> gpuUsageHistory: []
    property list<real> gpuTempHistory: []
    property list<real> cpuTempHistory: []
    property list<real> memoryUsageHistory: []
    property list<real> swapUsageHistory: []

    function kbToGbString(kb) {
        return (kb / (1024 * 1024)).toFixed(1) + " GB";
    }


    readonly property string gpuDevicePath: ""
    readonly property bool gpuPollingAllowed: false
    property bool gpuUsageAvailable: false
    function ensureRunning(): void { _runningRequested = true; if (!_held()) autoStop.restart(); if (!sample.running) sample.running=true; }
    function keepAlive(holder): void { if (holder && !_holders.includes(holder)) _holders=_holders.concat([holder]); else if (!holder) _anonymousHolders++; ensureRunning(); }
    function releaseKeepAlive(holder): void { if (holder) _holders=_holders.filter(h=>h!==holder); else _anonymousHolders=Math.max(0,_anonymousHolders-1); if (!_held()) autoStop.restart(); }
    function stop(): void { _runningRequested=false; previousCpuStats=undefined; }
    function history(list,value) { return list.concat([value]).slice(-historyLength); }
    Timer { id:autoStop; interval:root._autoStopDelayMs; onTriggered:if(!root._held())root.stop() }
    Timer { interval:1500; repeat:true; running:root._runningRequested; onTriggered:if(!sample.running)sample.running=true }
    Process {
        id:sample
        command:["/usr/local/libexec/quantum-bsd/sysinfo.py"]
        stdout:StdioCollector {
            onStreamFinished:{
                let d; try { d=JSON.parse(text); } catch (_) { return; }
                if(d.error)return;
                const previous=root.previousCpuStats;
                if(previous && d.cpuTotal>previous.total) root.cpuUsage=Math.max(0,Math.min(1,1-(d.cpuIdle-previous.idle)/(d.cpuTotal-previous.total)));
                root.previousCpuStats={total:d.cpuTotal,idle:d.cpuIdle};
                root.memoryTotal=d.ramTotalGb*1024*1024;
                root.memoryFree=Math.max(0,(d.ramTotalGb-d.ramUsedGb)*1024*1024);
                root.diskTotal=d.diskTotalGb*1024*1024;
                root.diskUsed=d.diskUsedGb*1024*1024;
                root.cpuTemp=d.temp??0;
                root.cpuUsageHistory=root.history(root.cpuUsageHistory,root.cpuUsage);
                root.memoryUsageHistory=root.history(root.memoryUsageHistory,root.memoryUsedPercentage);
                root.cpuTempHistory=root.history(root.cpuTempHistory,root.tempPercentage);
            }
        }
    }
}
