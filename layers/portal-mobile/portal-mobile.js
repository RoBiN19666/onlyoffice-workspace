/*
 * Mobile adaptation layer for ONLYOFFICE Workspace.
 *
 * The script only moves/adds presentational controls:
 *   - adds the menu button to the existing top bar;
 *   - opens the existing #studio_sidePanel as an off-canvas drawer;
 *   - shows the current user's avatar in the top bar (or a placeholder when
 *     no avatar is available) when the user name is hidden.
 *   - closes the inline file version history before the row action sheet.
 *   - lets the People filter reuse the mobile advanced-filter layout.
 *
 * It does not patch portal objects, XHR, templates or data.
 */
(function () {
    'use strict';

    var MEDIA = '(max-width: 1023px)';
    var mql = window.matchMedia ? window.matchMedia(MEDIA) : null;
    var state = {
        active: false,
        menuOpen: false,
        refs: null
    };

    function matches() {
        if (mql) return mql.matches;
        return window.innerWidth <= 1023;
    }

    function visibleTopbar() {
        var panels = document.querySelectorAll('.studio-top-panel');
        for (var i = 0; i < panels.length; i++) {
            if (panels[i].getClientRects().length) return panels[i];
        }
        return panels.length ? panels[0] : null;
    }

    function directChild(parent, tagName) {
        if (!parent) return null;
        for (var i = 0; i < parent.children.length; i++) {
            if (parent.children[i].tagName === tagName) return parent.children[i];
        }
        return null;
    }

    function setInert(el, value) {
        if (!el) return;
        if ('inert' in el) {
            el.inert = value;
        } else if (value) {
            el.setAttribute('inert', '');
        } else {
            el.removeAttribute('inert');
        }
    }

    function addAvatar(refs) {
        var box = refs.topbar ? refs.topbar.querySelector('.staff-profile-box') : null;
        if (!box) return;
        if (box.querySelector('.oom-avatar')) return;

        var nameEl = box.querySelector('.usr-prof');
        var name = nameEl ? nameEl.textContent.replace(/\s+/g, ' ').trim() : '';
        var avatar = document.createElement('span');
        avatar.className = 'oom-avatar';
        avatar.setAttribute('aria-hidden', 'true');
        var fallback =
            '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false">' +
            '<path d="M12 12a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zm0 2c-4.4 0-8 2.25-8 5v2h16v-2c0-2.75-3.6-5-8-5z"></path>' +
            '</svg>';
        var profile = window.Teamlab && window.Teamlab.profile;
        var source = profile ? (profile.avatarBig || profile.avatar || profile.avatarSmall) : '';
        if (source) {
            var image = document.createElement('img');
            image.className = 'oom-avatar-image';
            image.alt = '';
            image.decoding = 'async';
            image.addEventListener('error', function () {
                avatar.classList.remove('has-image');
                avatar.innerHTML = fallback;
            });
            image.src = source;
            avatar.classList.add('has-image');
            avatar.appendChild(image);
        } else {
            avatar.innerHTML = fallback;
        }

        var link = box.querySelector('.userLink');
        if (link) {
            link.insertBefore(avatar, link.firstChild);
        } else {
            box.insertBefore(avatar, box.firstChild);
        }

        refs.profileAttrs = [];
        function addAttr(name, value) {
            if (box.hasAttribute(name)) return;
            box.setAttribute(name, value);
            refs.profileAttrs.push(name);
        }
        if (name) {
            addAttr('aria-label', 'Профиль: ' + name);
            addAttr('title', name);
        }
        addAttr('role', 'button');
        addAttr('tabindex', '0');
        addAttr('aria-haspopup', 'true');

        refs.avatar = avatar;
        refs.profile = box;
    }

    function setProfileKeyboard(refs, on) {
        var box = refs.profile;
        if (!box) return;
        if (on) {
            refs.profileKeydown = function (event) {
                if (event.key === 'Enter' || event.key === ' ' || event.keyCode === 13 || event.keyCode === 32) {
                    event.preventDefault();
                    box.click();
                }
            };
            box.addEventListener('keydown', refs.profileKeydown);
        } else if (refs.profileKeydown) {
            box.removeEventListener('keydown', refs.profileKeydown);
            refs.profileKeydown = null;
        }
    }

    function labelProductMenu(refs) {
        if (!refs.topbar) return;
        var link = refs.topbar.querySelector('.product-menu .product-cur-link');
        var item = refs.topbar.querySelector('.product-menu');
        if (!item) return;
        var text = link ? link.textContent.replace(/\s+/g, ' ').trim() : '';
        if (!text) return;
        refs.productAttrs = [];
        if (!item.hasAttribute('aria-label')) {
            item.setAttribute('aria-label', 'Продукты: ' + text);
            refs.productAttrs.push('aria-label');
        }
        if (!item.hasAttribute('title')) {
            item.setAttribute('title', text);
            refs.productAttrs.push('title');
        }
        refs.product = item;
    }

    function adaptPeopleFilter(refs) {
        var filter = document.getElementById('peopleFilter');
        if (!filter || filter.classList.contains('files-filter')) return;
        filter.classList.add('files-filter');
        refs.peopleFilter = filter;
    }

    function addTopbarMenu(refs) {
        var topbar = refs.topbar;
        if (!topbar) return;
        var ul = directChild(topbar, 'UL');
        if (!ul) return;

        var item = document.createElement('li');
        item.className = 'oom-menu-item';
        var button = document.createElement('button');
        button.type = 'button';
        button.id = 'oom-menu-button';
        button.className = 'oom-menu-button';
        button.setAttribute('aria-label', 'Открыть меню');
        button.setAttribute('aria-controls', 'studio_sidePanel');
        button.setAttribute('aria-expanded', 'false');
        button.setAttribute('aria-haspopup', 'true');
        button.innerHTML =
            '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false">' +
            '<path d="M3 6h18v2H3V6zm0 5h18v2H3v-2zm0 5h18v2H3v-2z"></path>' +
            '</svg>';
        item.appendChild(button);
        ul.insertBefore(item, ul.firstChild);
        refs.menuItem = item;
        refs.menuButton = button;
    }

    function addDrawerHead(refs) {
        var nav = refs.nav;
        if (!nav) return;
        var head = document.createElement('div');
        head.className = 'oom-drawer-head';
        head.id = 'oom-drawer-head';
        var title = document.createElement('span');
        title.className = 'oom-drawer-title';
        title.textContent = 'Меню';
        var close = document.createElement('button');
        close.type = 'button';
        close.className = 'oom-drawer-close';
        close.id = 'oom-drawer-close';
        close.setAttribute('aria-label', 'Закрыть меню');
        close.textContent = '\u00d7';
        head.appendChild(title);
        head.appendChild(close);
        nav.insertBefore(head, nav.firstChild);
        refs.drawerHead = head;
        refs.closeButton = close;
    }

    function openMenu() {
        var refs = state.refs;
        if (!refs || !refs.nav || !refs.menuButton || state.menuOpen) return;
        state.menuOpen = true;
        document.documentElement.classList.add('oom-menu-open');
        refs.menuButton.setAttribute('aria-expanded', 'true');
        refs.menuButton.setAttribute('aria-label', 'Закрыть меню');
        refs.nav.removeAttribute('aria-hidden');
        setInert(refs.nav, false);
        if (refs.closeButton) {
            window.setTimeout(function () {
                if (!state.menuOpen || !refs.closeButton) return;
                try {
                    refs.closeButton.focus({ preventScroll: true });
                } catch (e) {
                    refs.closeButton.focus();
                }
            }, 30);
        }
    }

    function closeMenu(returnFocus) {
        var refs = state.refs;
        if (!refs || !state.menuOpen) return;
        state.menuOpen = false;
        document.documentElement.classList.remove('oom-menu-open');
        if (refs.menuButton) {
            refs.menuButton.setAttribute('aria-expanded', 'false');
            refs.menuButton.setAttribute('aria-label', 'Открыть меню');
        }
        refs.nav.setAttribute('aria-hidden', 'true');
        setInert(refs.nav, true);
        if (returnFocus && refs.menuButton) {
            try {
                refs.menuButton.focus({ preventScroll: true });
            } catch (e) {
                refs.menuButton.focus();
            }
        }
    }

    function isNavigationLink(target, nav) {
        var node = target;
        while (node && node !== nav) {
            if (node.nodeType === 1 && node.tagName === 'A' && node.hasAttribute('href')) {
                var href = node.getAttribute('href');
                if (href && href !== '#' && !/^javascript:/i.test(href)) return true;
            }
            node = node.parentNode;
        }
        return false;
    }

    function closeVersionHistory() {
        var versions = document.getElementById('contentVersions');
        if (!versions) return;
        if (window.ASC && window.ASC.Files && window.ASC.Files.Folders &&
            typeof window.ASC.Files.Folders.closeVersions === 'function') {
            try {
                window.ASC.Files.Folders.closeVersions();
                return;
            } catch (e) {
                /* fall through to removing the inline panel */
            }
        }
        var row = versions.parentNode;
        if (row) {
            row.classList.remove('display-versions', 'file-row-fix');
        }
        if (versions.parentNode) versions.parentNode.removeChild(versions);
    }

    function bindEvents(refs) {
        refs.onMenuClick = function (event) {
            event.preventDefault();
            if (state.menuOpen) closeMenu(true);
            else openMenu();
        };
        refs.onCloseClick = function (event) {
            event.preventDefault();
            closeMenu(true);
        };
        refs.onBackdropClick = function () {
            closeMenu(true);
        };
        refs.onNavClick = function (event) {
            if (!state.menuOpen) return;
            if (isNavigationLink(event.target, refs.nav)) closeMenu(false);
        };
        refs.onRowMenuClick = function (event) {
            var target = event.target;
            if (!target || !target.closest) return;
            if (!target.closest('#filesMainContent .file-row > .menu-small')) return;
            closeVersionHistory();
        };
        refs.onKeydown = function (event) {
            if (!state.menuOpen) return;
            if (event.key === 'Escape' || event.key === 'Esc' || event.keyCode === 27) {
                event.preventDefault();
                closeMenu(true);
            }
        };

        if (refs.menuButton) refs.menuButton.addEventListener('click', refs.onMenuClick);
        if (refs.closeButton) refs.closeButton.addEventListener('click', refs.onCloseClick);
        if (refs.backdrop) refs.backdrop.addEventListener('click', refs.onBackdropClick);
        if (refs.nav) refs.nav.addEventListener('click', refs.onNavClick, true);
        document.addEventListener('click', refs.onRowMenuClick, true);
        document.addEventListener('keydown', refs.onKeydown, true);
        setProfileKeyboard(refs, true);
    }

    function unbindEvents(refs) {
        if (!refs) return;
        if (refs.menuButton) refs.menuButton.removeEventListener('click', refs.onMenuClick);
        if (refs.closeButton) refs.closeButton.removeEventListener('click', refs.onCloseClick);
        if (refs.backdrop) refs.backdrop.removeEventListener('click', refs.onBackdropClick);
        if (refs.nav) refs.nav.removeEventListener('click', refs.onNavClick, true);
        if (refs.onRowMenuClick) document.removeEventListener('click', refs.onRowMenuClick, true);
        if (refs.onKeydown) document.removeEventListener('keydown', refs.onKeydown, true);
        setProfileKeyboard(refs, false);
    }

    function build() {
        if (state.refs || !matches()) return;
        if (!document.getElementById('studioPageContent')) return;

        document.documentElement.classList.add('oom-mobile');
        document.documentElement.classList.add('oom-garland-ready');
        if (document.querySelector('.auth-form-page') ||
            (document.getElementById('authForm') && !document.getElementById('studio_sidePanel'))) {
            document.documentElement.classList.add('oom-auth');
        }

        var refs = {};
        refs.topbar = visibleTopbar();
        refs.nav = document.getElementById('studio_sidePanel');

        if (refs.topbar && refs.nav) {
            addTopbarMenu(refs);

            if (refs.menuButton) {
                addDrawerHead(refs);
                refs.backdrop = document.createElement('div');
                refs.backdrop.className = 'oom-backdrop';
                refs.backdrop.id = 'oom-backdrop';
                refs.backdrop.setAttribute('aria-hidden', 'true');
                document.body.appendChild(refs.backdrop);

                refs.nav.setAttribute('aria-hidden', 'true');
                setInert(refs.nav, true);
                bindEvents(refs);
            }
        }

        addAvatar(refs);
        labelProductMenu(refs);
        adaptPeopleFilter(refs);
        state.refs = refs;
    }

    function destroy() {
        var refs = state.refs;
        if (!refs) return;

        closeMenu(false);
        unbindEvents(refs);

        if (refs.menuItem && refs.menuItem.parentNode) refs.menuItem.parentNode.removeChild(refs.menuItem);
        if (refs.drawerHead && refs.drawerHead.parentNode) refs.drawerHead.parentNode.removeChild(refs.drawerHead);
        if (refs.backdrop && refs.backdrop.parentNode) refs.backdrop.parentNode.removeChild(refs.backdrop);
        if (refs.avatar && refs.avatar.parentNode) refs.avatar.parentNode.removeChild(refs.avatar);
        if (refs.profile && refs.profileAttrs) {
            for (var i = 0; i < refs.profileAttrs.length; i++) {
                refs.profile.removeAttribute(refs.profileAttrs[i]);
            }
        }
        if (refs.product && refs.productAttrs) {
            for (var j = 0; j < refs.productAttrs.length; j++) {
                refs.product.removeAttribute(refs.productAttrs[j]);
            }
        }
        if (refs.peopleFilter) {
            refs.peopleFilter.classList.remove('files-filter');
        }
        if (refs.nav) {
            refs.nav.removeAttribute('aria-hidden');
            refs.nav.removeAttribute('inert');
            if ('inert' in refs.nav) refs.nav.inert = false;
        }

        state.refs = null;
        document.documentElement.classList.remove('oom-mobile', 'oom-auth', 'oom-menu-open', 'oom-garland-ready');
    }

    function sync() {
        var next = matches();
        if (next === state.active) return;
        state.active = next;
        if (next) build();
        else destroy();
    }

    function start() {
        state.active = matches();
        if (state.active) build();
        if (mql) {
            if (mql.addEventListener) mql.addEventListener('change', sync);
            else if (mql.addListener) mql.addListener(sync);
        }
        window.addEventListener('resize', sync);
        window.addEventListener('orientationchange', sync);
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', start);
    } else {
        start();
    }
})();
