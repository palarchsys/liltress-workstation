function cardScore(card) {
  if (card.isConnected) {
    const height = card.getBoundingClientRect().height;
    if (height) {
      return height;
    }
  }
  return 1 + card.querySelectorAll("li").length;
}

function emptyCols(count) {
  return Array.from({ length: count }, () => ({ score: 0, items: [] }));
}

function shortest(cols) {
  let best = cols[0];
  for (const col of cols) {
    if (col.score < best.score) {
      best = col;
    }
  }
  return best;
}

function place(cols, item) {
  const col = shortest(cols);
  col.items.push(item.card);
  col.score += item.score;
}

function columnNode(col) {
  const node = document.createElement("div");
  node.className = "balance-col";
  col.items.forEach((card) => node.append(card));
  return node;
}

function flatten(list) {
  const nested = [...list.querySelectorAll(".balance-col > .excl-card")];
  if (nested.length) {
    return nested;
  }
  return [...list.children].filter((node) => node.classList.contains("excl-card"));
}

export function rebalanceLive(root) {
  root.querySelectorAll(".excl-list.is-balanced").forEach((list) => {
    const cards = flatten(list);
    list.replaceChildren(...cards);
    list.classList.remove("is-balanced");
    balanceColumns(list, 3);
  });
}

function columnCount(list, count) {
  const body = list.ownerDocument && list.ownerDocument.body;
  if (body && body.classList.contains("page-chk")) {
    return 2;
  }
  return count;
}

export function balanceColumns(list, count) {
  if (!list) {
    return;
  }
  const columns = columnCount(list, count);
  const cards = [...list.children].filter((node) => node.classList.contains("excl-card"));
  if (cards.length < 2) {
    return;
  }
  const ranked = cards.map((card) => ({ card, score: cardScore(card) }));
  ranked.sort((left, right) => right.score - left.score);
  const cols = emptyCols(columns);
  ranked.forEach((item) => place(cols, item));
  list.replaceChildren(...cols.map(columnNode));
  list.classList.add("is-balanced");
}
