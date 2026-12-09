export function pageStem(leaf) {
  return leaf.replace(/\.html$/, "").replace(/^service-/, "");
}

export function productOf(pathname) {
  const head = String(pathname || "").split("/").filter(Boolean)[0];
  return head === "server" ? "server" : "workstation";
}

export function cleanPath(pathname) {
  const parts = String(pathname).split("/").filter(Boolean);
  if (parts.length !== 2 || !parts[1].endsWith(".html")) {
    return pathname;
  }
  const stem = pageStem(parts[1]);
  if (stem === "mosaic") {
    return `/${parts[0]}`;
  }
  return `/${parts[0]}/${stem}`;
}

export function fileNames(leaf) {
  if (!leaf || leaf === "mosaic") {
    return ["mosaic.html"];
  }
  return [`${leaf}.html`, `service-${leaf}.html`];
}

export function publicPath(product, leaf) {
  const stem = pageStem(leaf);
  if (!stem || stem === "mosaic") {
    return `/${product}`;
  }
  return `/${product}/${stem}`;
}

export function rewriteLinks(html, product) {
  return html.replace(/href="([^"]+)"/g, (full, href) => {
    if (!href.endsWith(".html") || href.startsWith("/") || href.startsWith("#") || href.includes(":")) {
      return full;
    }
    return `href="${publicPath(product, href)}"`;
  });
}
