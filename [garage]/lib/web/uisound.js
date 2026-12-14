(function () {
    if (window.__gtadevUiSound) return;
    window.__gtadevUiSound = true;

    var script = document.currentScript;
    var extra = script && script.getAttribute('data-interactive');
    var INTERACTIVE = 'button,[role="button"],[role="tab"],[role="option"],[role="menuitem"],[role="checkbox"],[role="switch"],a[href],summary,select,input[type="checkbox"],input[type="radio"],[data-sound],[onclick]' + (extra ? ',' + extra : '');
    var last = 0;
    var lastScroll = 0;
    var FIELDS = 'input,textarea,select,[contenteditable="true"]';

    if (!document.getElementById('gtadev-focus-guard')) {
        var guard = document.createElement('style');
        guard.id = 'gtadev-focus-guard';
        guard.textContent = '*:focus,*:focus-visible{outline:none!important;}';
        (document.head || document.documentElement).appendChild(guard);
    }

    document.addEventListener('keydown', function (event) {
        if (event.key !== 'Tab') return;
        var target = event.target instanceof Element ? event.target : null;
        if (target && target.closest(FIELDS)) return;
        event.preventDefault();
    }, true);

    function play(name) {
        if (!name || name === 'none') return;
        var now = Date.now();
        if (now - last < 25) return;
        last = now;
        fetch('https://lib/gtadev:ui:sound', { method: 'POST', body: JSON.stringify({ name: name }) }).catch(function () {});
    }

    function nearest(target) {
        return target && target.closest ? target.closest(INTERACTIVE) : null;
    }

    function disabled(node) {
        return node.disabled === true || node.getAttribute('aria-disabled') === 'true' || node.hasAttribute('data-disabled');
    }

    function scrollable(target, deltaY) {
        var node = target instanceof Element ? target : null;
        while (node && node !== document.body) {
            var style = getComputedStyle(node);
            if (/(auto|scroll)/.test(style.overflowY) && node.scrollHeight > node.clientHeight + 1) {
                var room = deltaY > 0 ? node.scrollHeight - node.clientHeight - node.scrollTop : node.scrollTop;
                return room >= 1;
            }
            node = node.parentElement;
        }
        return false;
    }

    document.addEventListener('click', function (event) {
        var node = nearest(event.target);
        if (!node || disabled(node)) return;
        play(node.getAttribute('data-sound') || 'select');
    }, true);

    document.addEventListener('pointerover', function (event) {
        var node = nearest(event.target);
        if (!node || disabled(node)) return;
        if (event.relatedTarget && nearest(event.relatedTarget) === node) return;
        var hover = node.getAttribute('data-hover') || (node.getAttribute('data-sound') === 'none' ? 'none' : 'nav');
        play(hover);
    }, true);

    document.addEventListener('wheel', function (event) {
        if (!event.deltaY) return;
        var now = Date.now();
        if (now - lastScroll < 90) return;
        if (!scrollable(event.target, event.deltaY)) return;
        lastScroll = now;
        play('nav');
    }, { capture: true, passive: true });

    window.GTADEVSound = { play: play };
})();
