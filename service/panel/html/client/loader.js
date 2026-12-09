function buildLoader(doc) {
  const loader = doc.createElement("div");
  loader.className = "loader";
  const box = doc.createElement("div");
  box.className = "loader-box";
  const ring = doc.createElement("div");
  ring.className = "loading-ring";
  ring.setAttribute("aria-hidden", "true");
  const spinner = doc.createElement("progress");
  spinner.className = "loading-spinner visually-hidden";
  spinner.setAttribute("aria-label", "Chargement");
  box.append(ring, spinner);
  loader.append(box);
  return loader;
}

export function mountLoader(root) {
  const body = root.body || root;
  const shell = body.querySelector(".shell");
  if (!shell || shell.querySelector(".loader")) {
    return;
  }
  shell.append(buildLoader(body.ownerDocument));
}

const LOAD_MINIMUM = 200;
let loadStarted = 0;

export function setLoading(on) {
  if (on) {
    loadStarted = performance.now();
  }
  document.body.toggleAttribute("data-loading", on);
}

export function holdLoading() {
  const remain = LOAD_MINIMUM - (performance.now() - loadStarted);
  if (remain <= 0) {
    return Promise.resolve();
  }
  return new Promise((resolve) => {
    window.setTimeout(resolve, remain);
  });
}
