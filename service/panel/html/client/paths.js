export function pageStem(leaf) {
  return String(leaf || "").replace(/\.html$/, "").replace(/^service-/, "");
}

export function cleanPath(pathname) {
  const parts = String(pathname).split("/").filter(Boolean);
  if (parts.length !== 1 || !parts[0].endsWith(".html")) {
    return pathname;
  }
  const stem = pageStem(parts[0]);
  if (!stem || stem === "mosaic") {
    return "/";
  }
  return `/${stem}`;
}

export function fileNames(leaf) {
  if (!leaf || leaf === "mosaic") {
    return ["mosaic.html"];
  }
  return [`${leaf}.html`, `service-${leaf}.html`];
}

export function publicPath(leaf) {
  const stem = pageStem(leaf);
  if (!stem || stem === "mosaic") {
    return "/";
  }
  return `/${stem}`;
}

function apiPath(action) {
  return action.replace(/^\/api\/(?:workstation|server)\//, "/api/");
}

export function rewriteLinks(html) {
  const linked = html.replace(/href="([^"]+)"/g, (full, href) => {
    if (!href.endsWith(".html") || href.startsWith("/") || href.startsWith("#") || href.includes(":")) {
      return full;
    }
    return `href="${publicPath(href)}"`;
  });
  return linked.replace(/action="(\/api\/(?:workstation|server)\/[^"]+)"/g, (full, action) => {
    return `action="${apiPath(action)}"`;
  });
}
