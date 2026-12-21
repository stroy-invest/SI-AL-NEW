// Initialize only after Business Central has created the controlAddIn host.
(function () {
    let started = false;
    let attempts = 0;
    function start() {
        if (started) return;
        const host = document.getElementById('controlAddIn');
        if (!host) {
            if (++attempts < 120) { window.requestAnimationFrame(start); return; }
            console.error('SI Config Workspace: controlAddIn host not found after waiting');
            return;
        }
        try {
            if (typeof siConfigWorkspaceInitialize !== 'function')
                throw new Error('SI Config Workspace layout script is not loaded');
            siConfigWorkspaceInitialize();
            started = true;
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('ControlReady', []);
        } catch (error) {
            console.error('SI Config Workspace initialization failed:', error);
            host.textContent = 'Помилка ініціалізації дерева конфігурацій. Перевірте Console (F12).';
        }
    }
    if (document.readyState === 'loading')
        document.addEventListener('DOMContentLoaded', start, { once: true });
    else start();
})();
