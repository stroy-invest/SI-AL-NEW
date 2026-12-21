// Initialize only after Business Central has created the controlAddIn host.
(function () {
    let started = false;
    let attempts = 0;
    function start() {
        if (started) return;
        const host = document.getElementById('controlAddIn');
        if (!host) {
            if (++attempts < 120) { window.requestAnimationFrame(start); return; }
            console.error('SI Config Wizard V2: controlAddIn host not found after waiting');
            return;
        }
        try {
            if (typeof siConfigWizardV2Initialize !== 'function')
                throw new Error('SI Config Wizard V2 layout script is not loaded');
            siConfigWizardV2Initialize();
            started = true;
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('ControlReady', []);
        } catch (error) {
            console.error('SI Config Wizard V2 initialization failed:', error);
            host.textContent = 'Помилка ініціалізації майстра. Перевірте Console (F12).';
        }
    }
    if (document.readyState === 'loading')
        document.addEventListener('DOMContentLoaded', start, { once: true });
    else start();
})();
