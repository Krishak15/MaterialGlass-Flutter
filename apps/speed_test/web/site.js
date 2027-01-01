// The page around the live preview. lib/site.dart is the other side of
// window.glassSite.
(() => {
  const root = document.documentElement;
  const $ = (id) => document.getElementById(id);
  const make = (tag, props = {}, ...children) => {
    const element = Object.assign(document.createElement(tag), props);
    element.append(...children);
    return element;
  };

  // The theme, which the page and the preview share.

  const theme = $('theme');
  let demo = null;
  const isDark = () => root.dataset.theme === 'dark';
  function showTheme() {
    theme.setAttribute('aria-pressed', String(isDark()));
    document.querySelector('meta[name="theme-color"]').content =
      isDark() ? '#131217' : '#fdfcfe';
  }
  function setTheme(dark) {
    if (dark === isDark()) return;
    root.dataset.theme = dark ? 'dark' : 'light';
    try { localStorage.setItem('theme', root.dataset.theme); } catch {}
    showTheme();
  }
  theme.hidden = false;
  theme.addEventListener('click', () => {
    setTheme(!isDark());
    demo?.dark(isDark());
  });
  showTheme();

  // The settings.

  let shape = {};
  let state = null;

  // A color, or the address of a picture.
  const paint = (option) => option.startsWith('#') ? option
    : `url("${new URL(option, document.baseURI)}") center / cover`;

  function choice(control, name, onPick) {
    const inputs = control.options.map((option, i) => {
      const input = make('input', { type: 'radio', name });
      input.addEventListener('change', () => onPick(i));
      return input;
    });
    const labels = inputs.map((input, i) => {
      const option = control.options[i];
      if (!control.dots) return make('label', {}, input, option);
      const dot = make('i');
      dot.style.setProperty('--dot', paint(option));
      input.title = control.names[i];
      input.setAttribute('aria-label', control.names[i]);
      return make('label', {}, input, dot);
    });
    const group = make('div', { className: 'choices' }, ...labels);
    group.setAttribute('role', 'radiogroup');
    group.setAttribute('aria-label', control.title ?? 'Style');
    return [group, (next) => inputs.forEach((input, i) => {
      input.checked = i === next.value;
      if (next.dots) labels[i].lastChild.style.setProperty('--dot', paint(next.options[i]));
    })];
  }

  function row(control, index) {
    const pick = (value) => demo.pick(index, value);
    const id = `control-${index}`;
    const title = control.title ?? 'Style';
    if (control.kind === 'switch') {
      const input = make('input', { type: 'checkbox', className: 'toggle', id });
      input.setAttribute('role', 'switch');
      input.addEventListener('change', () => pick(input.checked));
      return [
        make('div', { className: 'row' },
          make('label', { className: 'name', htmlFor: id }, title), input),
        (next) => { input.checked = next.value; },
      ];
    }
    if (control.kind === 'slider') {
      const input = make('input', { type: 'range', id, min: control.min,
        max: control.max, step: (control.max - control.min) / 200 });
      // The input says it too.
      const shown = make('span', { className: 'shown', ariaHidden: 'true' });
      input.addEventListener('input', () => pick(input.valueAsNumber));
      return [
        make('div', { className: 'row' },
          make('label', { className: 'name', htmlFor: id }, title),
          make('div', { className: 'range' }, input, shown)),
        (next) => {
          input.value = next.value;
          input.setAttribute('aria-valuetext', next.shown);
          shown.textContent = next.shown;
        },
      ];
    }
    if (control.kind === 'text') {
      const input = make('input', { type: 'text', className: 'typed', id,
        maxLength: control.maxLength, placeholder: control.hint,
        autocomplete: 'off', spellcheck: false });
      input.addEventListener('input', () => pick(input.value));
      return [
        make('div', { className: 'row' },
          make('label', { className: 'name', htmlFor: id }, title), input),
        // Setting it also moves the cursor to its end.
        (next) => { if (input.value !== next.value) input.value = next.value; },
      ];
    }
    if (control.kind === 'actions') {
      const buttons = control.options.map((option, i) => {
        const button = make('button', { type: 'button' }, option);
        button.addEventListener('click', () => pick(i));
        return button;
      });
      const group = make('div', { className: 'actions' }, ...buttons);
      if (control.title) {
        group.setAttribute('role', 'group');
        group.setAttribute('aria-label', control.title);
      }
      return [
        make('div', { className: 'row' },
          make('span', { className: 'name', ariaHidden: 'true' }, control.title ?? ''), group),
        () => {},
      ];
    }
    const [group, update] = choice(control, id, pick);
    return [
      make('div', { className: 'row' },
        make('span', { className: 'name', ariaHidden: 'true' }, title), group),
      update,
    ];
  }

  // Makes the controls again only if there are others, so that a slider keeps
  // the finger that is on it.
  function show(place, controls, build) {
    const key = JSON.stringify([state.page, controls.map((control) =>
      [control.kind, control.title, control.dots ? control.options.length : control.options, control.min, control.max])]);
    if (shape[place]?.key !== key) {
      const rows = controls.map(build);
      $(place).replaceChildren(...rows.map(([element]) => element));
      shape[place] = { key, updates: rows.map(([, update]) => update) };
    }
    controls.forEach((control, i) => shape[place].updates[i](control));
  }

  window.glassSite = {
    ready(given) {
      demo = given;
      demo.dark(isDark());
      openDemo();
    },
    update(json) {
      state = JSON.parse(json);
      render();
    },
  };
  $('reset').addEventListener('click', () => demo.reset());

  function render() {
    if (state?.page !== $('demo').dataset.page) return;
    $('status').hidden = true;
    $('app').inert = false;
    setTheme(state.dark);
    $('demo').classList.toggle('takes-drags', state.takesDrags);
    $('hint').textContent = state.hint;
    show('backdrops', state.backdrops.length
      ? [{ title: 'Backdrop', options: state.backdrops, value: state.backdrop }] : [],
      (control) => choice(control, 'backdrop', (i) => demo.backdrop(i)));
    show('photos', state.photos.length
      ? [{ title: 'Photo', dots: true, names: state.photoNames, options: state.photos, value: state.photo }] : [],
      (control) => choice(control, 'photo', (i) => demo.photo(i)));
    show('seeds', [{ title: 'Color', dots: true, names: state.seedNames, options: state.seeds, value: state.seed }],
      (control) => choice(control, 'seed', (i) => demo.seed(i)));
    show('component', state.component, row);
    show('glass', state.glass, (control, i) => row(control, state.component.length + i));
    $('more').hidden = false;
    if (!state.canReset && document.activeElement === $('reset')) {
      $('more').firstElementChild.focus();
    }
    $('reset').hidden = !state.canReset;
    settle();
  }

  // The preview starts with the first page that has one, and then stays.

  // Until it is there, it must not take the focus.
  $('app').inert = true;
  let started = false;
  function openDemo() {
    const page = $('demo').dataset.page;
    if (!page) return;
    if (demo) {
      demo.open(page);
      // It sends nothing if it is still on this page.
      render();
    } else if (!started) {
      started = true;
      const script = make('script', { src: 'flutter_bootstrap.js', async: true });
      script.addEventListener('error', () => window.glassSite.failed());
      document.body.append(script);
    }
  }
  window.glassSite.failed = () => {
    const again = make('button', { type: 'button', className: 'try-again' }, 'Try again');
    again.addEventListener('click', () => location.reload());
    $('status').hidden = false;
    $('status').replaceChildren(
      "The preview couldn't load. Check your connection, or try a newer browser.", again);
  };

  // Going to another page without loading the preview again.

  const nav = $('nav');
  const openNav = $('open-nav');
  openNav.hidden = false;
  function setNav(open) {
    nav.classList.toggle('open', open);
    openNav.setAttribute('aria-expanded', String(open));
    document.body.style.overflow = open ? 'hidden' : '';
    // It covers these.
    $('content').inert = open;
    document.querySelector('.skip').inert = open;
  }
  openNav.addEventListener('click', () => setNav(!nav.classList.contains('open')));
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && nav.classList.contains('open')) {
      setNav(false);
      openNav.focus();
    }
  });
  matchMedia('(min-width: 821px)').addEventListener('change', () => setNav(false));

  // Where the page was scrolled to. The browser would put it back too soon.
  history.scrollRestoration = 'manual';
  let wanted = null;
  const save = () => history.replaceState({ y: scrollY }, '');
  let saving;
  addEventListener('scroll', () => {
    clearTimeout(saving);
    saving = setTimeout(save, 100);
  }, { passive: true });
  addEventListener('pagehide', save);
  for (const type of ['wheel', 'touchstart', 'pointerdown', 'keydown']) {
    addEventListener(type, () => (wanted = null), { passive: true, capture: true });
  }
  // Again when the settings are there, which move what is below them.
  function settle() {
    if (wanted !== null) scrollTo(0, wanted);
    wanted = null;
  }

  let visit = 0;
  async function go(url, { back = false } = {}) {
    const mine = ++visit;
    let next;
    try {
      const response = await fetch(url);
      if (!response.ok) throw new Error(response.status);
      next = new DOMParser().parseFromString(await response.text(), 'text/html');
    } catch {
      location.href = url;
      return;
    }
    if (mine !== visit) return;
    clearTimeout(saving);
    if (!back) {
      save();
      history.pushState({ y: 0 }, '', url);
    }
    document.title = next.title;
    for (const query of ['link[rel="canonical"]', 'meta[name="description"]']) {
      document.querySelector(query).replaceWith(next.querySelector(query));
    }
    const list = nav.scrollTop;
    for (const part of document.querySelectorAll('[data-swap]')) {
      part.replaceWith(next.querySelector(`[data-swap="${part.dataset.swap}"]`));
    }
    nav.scrollTop = list;
    const section = $('demo');
    const from = next.getElementById('demo');
    section.dataset.page = from.dataset.page;
    section.hidden = from.hidden;
    document.querySelector('.skip').href = `${location.pathname}#content`;
    setNav(false);
    enhance();
    if (!back || document.activeElement === document.body) {
      $('content').focus({ preventScroll: true });
    }
    wanted = back ? history.state?.y ?? 0 : 0;
    scrollTo(0, wanted);
    openDemo();
  }
  document.addEventListener('click', (event) => {
    const link = event.target.closest('a[data-nav]');
    if (!link || event.defaultPrevented || event.button !== 0 ||
        event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    if (link.href === location.href) setNav(false);
    else go(link.href);
  });
  let here = location.pathname;
  addEventListener('popstate', () => {
    clearTimeout(saving);
    if (location.pathname !== here) go(location.href, { back: true });
    else visit++; // Back before the next page came.
  });

  function enhance() {
    here = location.pathname;
    for (const button of document.querySelectorAll('.copy')) {
      button.hidden = false;
      let above = button.parentElement;
      while (above && !/^H[23]$/.test(above.tagName)) above = above.previousElementSibling;
      const label = `Copy code: ${above?.textContent ?? document.querySelector('h1').textContent}`;
      button.setAttribute('aria-label', label);
      button.onclick = async () => {
        try {
          await navigator.clipboard.writeText(
            button.parentElement.querySelector('code').textContent);
          button.textContent = 'Copied';
        } catch {
          button.textContent = "Can't copy";
        }
        $('said').textContent = button.textContent;
        setTimeout(() => {
          button.textContent = 'Copy';
          $('said').textContent = '';
        }, 2000);
      };
    }
  }
  enhance();
  // Also on the page for wrong addresses, which doesn't know its own.
  document.querySelector('.skip').href = `${location.pathname}#content`;
  const current = nav.querySelector('[aria-current]');
  if (current) nav.scrollTop = current.offsetTop - nav.clientHeight / 2;
  if (!location.hash) {
    wanted = history.state?.y ?? 0;
    scrollTo(0, wanted);
  }
  openDemo();
})();
