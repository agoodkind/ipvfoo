/*
Copyright (C) 2011  Paul Marks  http://www.pmarks.net/

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

import {
  addEventListenersForFirefoxLinks,
  AFLAG_CACHE,
  AFLAG_PREFETCH,
  AFLAG_WORKER,
  DFLAG_CONNECTED,
  DFLAG_H1,
  DFLAG_H2,
  DFLAG_H3,
  DFLAG_NO_TLS,
  DFLAG_WEBSOCKET,
  iconPath,
  IS_MOBILE,
  isFirefox,
  isSafari,
  lookupMenuTitle,
  optionsReady,
  REGULAR_COLOR,
  removeChildren,
  selectionToLookupUrl,
  setColorIsDarkMode
} from "./lib/common.js";
import grayH1Url from "./assets/gray_h1.png";
import grayH2Url from "./assets/gray_h2.png";
import grayH3Url from "./assets/gray_h3.png";
import grayQuestionUrl from "./assets/gray_question.png";
import prefetchUrl from "./assets/prefetch.png";
import grayLockUrl from "./assets/gray_lock.png";
import grayUnlockUrl from "./assets/gray_unlock.png";
import websocketUrl from "./assets/websocket.png";
import serviceworkerUrl from "./assets/serviceworker.png";
import cachedArrowUrl from "./assets/cached_arrow.png";
import snipUrl from "./assets/snip.png";
import tableBgUrl from "./assets/1x1_808080.png";

const ALL_URLS = '<all_urls>'

// Snip domains longer than this, to avoid horizontal scrolling.
const LONG_DOMAIN = 50;

const tabId = window.location.hash.substr(1);

let table = null;
let gSawHttpGt1 = false;
let port = null;

window.onload = async function() {
  table = document.getElementById("addr_table");
  table.onmousedown = handleMouseDown;
  // Set table background image from inlined PNG
  table.style.backgroundImage = `url("${tableBgUrl}")`;
  addEventListenersForFirefoxLinks(document.body);
  if (IS_MOBILE) {
    document.getElementById("mobile_footer").style.display = "flex";

    document.addEventListener("selectionchange", redrawLookupBubble);
    const resizeObserver = new ResizeObserver(redrawLookupBubble);
    resizeObserver.observe(table);
  }
  if (/^[0-9]+$/.test(tabId)) {
    await beg();
    connectToExtension();
  } else if (tabId) {
    throw new Error(`Bad tabId: ${tabId}`);
  } else {
    console.log("No tabId, using test table")
    const TEST_TUPLES = [
      ["ipv6.example.com", "2001:db8::f00", "6", DFLAG_H1],
      ["ipv4.example.com", "192.0.2.9", "4", DFLAG_NO_TLS],
      ["cached.example.com", "2001:db8::f00", "6", DFLAG_H3 | AFLAG_CACHE],
    ];
    pushAll(TEST_TUPLES, "646", REGULAR_COLOR, 0, true);
  }
};

// Monitor for dark mode updates.
const darkModeQuery = window.matchMedia('(prefers-color-scheme: dark)');
let darkMode = darkModeQuery.matches;
darkModeQuery.addEventListener("change", async (event) => {
  darkMode = event.matches;
  await optionsReady;
  if (lastColor) {
    setColorIsDarkMode(lastColor, darkMode);
  }
});

async function beg() {
  const p = await chrome.permissions.getAll();
  for (const origin of p.origins) {
    if (origin == ALL_URLS) {
      return;  // We already have permission.
    }
  }
  const button = document.getElementById("beg");
  button.style.display = "block";  // visible
  button.addEventListener("click", async () => {
    // We need to close the popup before awaiting, otherwise
    // Firefox (at least version 116 on Windows) renders the
    // permission dialog underneath the popup.
    const promise = chrome.permissions.request({origins: [ALL_URLS]});
    window.close();
    await promise;
  });
}

function redrawLookupBubble() {
  const bubble = document.getElementById("lookup_bubble");
  const sel = window.getSelection();
  const text = sel.toString();
  const menuTitle = lookupMenuTitle(text);
  const href = selectionToLookupUrl(text)?.href;

  if (!(menuTitle && href)) {
    bubble.style.display = "none";
    return;
  }

  const link = document.getElementById("lookup_link");
  link.textContent = menuTitle;
  link.href = href;

  const selRect = sel.getRangeAt(0).getBoundingClientRect();
  const tableRect = table.getBoundingClientRect();

  bubble.style.display = "block";
  bubble.style.top = `${selRect.bottom + window.scrollY + 5}px`;
  bubble.style.setProperty('--bubble-left', `${selRect.left - 10}px`);
  bubble.style.setProperty('--table-left', `${tableRect.left}px`);
  bubble.style.setProperty('--table-width', `${tableRect.width}px`);

  const bubbleRect = bubble.getBoundingClientRect();
  bubble.style.setProperty('--bubble-width', `${bubbleRect.width}px`);
}

function connectToExtension() {
  if (port) {
    console.log("connectToExtension", "port already connected", port);
    return;
  }
  port = chrome.runtime.connect(null, {name: tabId});
  VERBOSE1: console.log("connectToExtension", port);

  port.onMessage.addListener(async (msg) => {
    document.bgColor = "";
    VERBOSE1: console.log("onMessage", msg.cmd, msg);
    if (isSafari) { 
      // relay message to background page because debugging safari popup is hard
      VERBOSE3: port.postMessage({cmd: "ack", msg});
    }
    switch (msg.cmd) {
      case "pushAll":
        return pushAll(msg.tuples, msg.pattern, msg.color, msg.spillCount, msg.sawHttpGt1);
      case "pushOne":
        return pushOne(msg.tuple);
      case "pushPattern":
        return pushPattern(msg.pattern, msg.color);
      case "pushSpillCount":
        return pushSpillCount(msg.spillCount);
      case "shake":
        return shake();
    }
  });

  port.postMessage({cmd: "popupLoaded"});

  port.onDisconnect.addListener(() => {
    document.bgColor = "lightpink";
    port = null;
    setTimeout(connectToExtension, 1);
  });
}

// Clear the table, and fill it with new data.
function pushAll(tuples, pattern, color, spillCount, sawHttpGt1) {
  gSawHttpGt1 = sawHttpGt1;
  removeChildren(table);
  for (let i = 0; i < tuples.length; i++) {
    table.appendChild(makeRow(i == 0, tuples[i]));
  }
  pushPattern(pattern, color);
  pushSpillCount(spillCount);
}

// Insert or update a single table row.
function pushOne(tuple) {
  const domain = tuple[0];
  let insertHere = null;
  let isFirst = true;
  for (let tr = table.firstChild; tr; tr = tr.nextSibling) {
    if (tr._domain == domain) {
      // Found an exact match.  Update the row.
      minimalCopy(makeRow(isFirst, tuple), tr);
      return;
    }
    if (isFirst) {
      isFirst = false;
    } else if (tr._domain > domain) {
      insertHere = tr;
      break;
    }
  }
  // No exact match.  Insert the row in alphabetical order.
  table.insertBefore(makeRow(false, tuple), insertHere);
  if (IS_MOBILE) {
    zoomHack();
  } else {
    scrollbarHack();
  }
}

let lastPattern = "";
let lastColor = "";  // regular/incognito color scheme
function pushPattern(pattern, color) {
  if (lastColor != color) {
    lastColor = color;
    setColorIsDarkMode(lastColor, darkMode);
  }
  if (!IS_MOBILE) {
    return;
  }
  if (lastPattern != pattern) {
    lastPattern = pattern;
  } else {
    return;
  }
  for (const color of ["darkfg", "lightfg"]) {
    const img = document.getElementById(`pattern_icon_${color}`);
    img.src = iconPath(pattern, 32, color);
  }
}

// Count must be a number.
function pushSpillCount(count) {
  document.getElementById("spill_count_container").style.display =
      count == 0 ? "none" : "block";
  removeChildren(document.getElementById("spill_count")).appendChild(
      document.createTextNode(count));
  if (IS_MOBILE) {
    zoomHack();
  } else {
    scrollbarHack();
  }
}

// Shake the content (for 500ms) to signal an error.
function shake() {
  document.body.className = "shake";
  setTimeout(function() {
    document.body.className = "";
  }, 600);
}

// On mobile, zoom in so the table fills the viewport.
function zoomHack() {
  // This value is actually a bit smaller than we want,
  // but apparently a too-narrow viewport results in a best-fit zoom.
  const tableWidth = document.querySelector('table').offsetWidth;
  document.querySelector('meta[name="viewport"]').setAttribute('content', `width=${tableWidth}`);

  // Leave room to the right for the text selection handle,
  // to prevent jittery zooming if the user selects an IP address.
  // 8% of the table width seems reasonable.
  table.style.setProperty('--cache-min-width', `${tableWidth * 0.08}px`);
}

// Workaround for https://bugzilla.mozilla.org/show_bug.cgi?id=1395025
let redrawn = false;
function scrollbarHack() {
  if (!isFirefox) {
    return;  // nothing to do on Chrome.
  }
  setTimeout(() => {
    const e = document.documentElement;
    if (e.scrollHeight > e.clientHeight) {
      document.body.style.paddingRight = '20px';
    } else if (!redrawn) {
      document.body.classList.toggle('force-redraw');
      redrawn = true;
    }
  }, 200);
}

// Copy the contents of src into dst, making minimal changes.
function minimalCopy(src, dst) {
  dst.className = src.className;
  for (let s = src.firstChild, d = dst.firstChild, sNext, dNext;
       s && d;
       s = sNext, d = dNext) {
    sNext = s.nextSibling;
    dNext = d.nextSibling;
    // First, sync up the class names.
    d.className = s.className = s.className;
    // Only replace the whole node if something changes.
    // That way, we avoid stomping on the user's selected text.
    if (!d.isEqualNode(s)) {
      dst.replaceChild(s, d);
    }
  }
}

function makeImg(src, title) {
  const img = document.createElement("img");
  img.src = src;
  img.title = title;
  return img;
}

function makeHttpImg(flags) {
  if (flags & DFLAG_NO_TLS) {
    return makeImg(
        grayUnlockUrl,
        "Some connections do not use TLS.");
  }
  if (gSawHttpGt1) {
    if (flags & DFLAG_H3) {
      return makeImg(
          grayH3Url,
          "HTTP/3 (with TLS) is the max version seen.");
    }
    if (flags & DFLAG_H2) {
      return makeImg(
          grayH2Url,
          "HTTP/2 (with TLS) is the max version seen.");
    }
    if (flags & DFLAG_H1) {
      return makeImg(
          grayH1Url,
          "HTTP/1.x (with TLS) is the max version seen.");
    }
  } else if (flags & (DFLAG_H1 | DFLAG_H2 | DFLAG_H3)) {
    return makeImg(
        grayLockUrl,
        "All connections use TLS.");
  }
  return makeImg(
      grayQuestionUrl,
      "Failed to parse HTTP status.");
}

function makeSelectMe(...children) {
  const span = document.createElement("span");
  span.className = "selectMe";
  for (const child of children) {
    if (child instanceof Node) {
      span.appendChild(child);
    } else {
      span.appendChild(document.createTextNode(child));
    }
  }
  return span;
}

function makeRow(isFirst, tuple) {
  const domain = tuple[0];
  const addr = tuple[1];
  const version = tuple[2];
  const flags = tuple[3];

  const tr = document.createElement("tr");
  if (isFirst) {
    tr.className = "mainRow";
  }

  // Build the HTTP icon for the "zeroth" pseudo-column.
  const httpImg = makeHttpImg(flags);
  httpImg.className = "httpImg";

  // Build the "Domain" column.
  const domainTd = document.createElement("td");
  domainTd.appendChild(httpImg);
  domainTd.appendChild(makeSelectMe(
      domain.length > LONG_DOMAIN ? makeSnippedText(domain, Math.floor(LONG_DOMAIN / 2)) : domain));
  domainTd.className = "domainTd";
  domainTd.onclick = handleClick;
  domainTd.oncontextmenu = handleContextMenu;

  // Build the "Address" column.
  const addrTd = document.createElement("td");
  let addrClass = "";
  switch (version) {
    case "4": addrClass = " ip4"; break;
    case "6": addrClass = " ip6"; break;
  }
  const connectedClass = (flags & DFLAG_CONNECTED) ? " highlight" : "";
  addrTd.className = `addrTd${addrClass}${connectedClass}`;
  const match = addr.match(/^(.*:)(\d+[.]\d+[.]\d+[.]\d+)$/);
  if (match) {
    addrTd.appendChild(makeSelectMe(match[1], makeSelectMe(match[2])));
  } else {
    addrTd.appendChild(makeSelectMe(addr));
  }

  addrTd.onclick = handleClick;
  addrTd.oncontextmenu = handleContextMenu;

  // Build the (possibly invisible) "WebSocket/Cached" column.
  // We don't need to worry about drawing both, because a cached WebSocket
  // would be nonsensical.
  //
  // Now that we also have a Service Worker icon, I just made it replace
  // the Cached icon because I'm too lazy to align multiple columns properly.
  const cacheTd = document.createElement("td");
  cacheTd.className = `cacheTd${connectedClass}`;
  if (flags & DFLAG_WEBSOCKET) {
    cacheTd.appendChild(
        makeImg(websocketUrl, "WebSocket handshake; connection may still be active."));
    cacheTd.style.paddingLeft = '6pt';
  } else if (flags & AFLAG_PREFETCH) {
    cacheTd.appendChild(
        makeImg(prefetchUrl, "Prefetched request; may be proxied."));
    cacheTd.style.paddingLeft = '6pt';
  } else if (flags & AFLAG_WORKER) {
    cacheTd.appendChild(
        makeImg(serviceworkerUrl, "Service Worker request; possibly from a different tab."));
    cacheTd.style.paddingLeft = '6pt';
  } else if (flags & AFLAG_CACHE) {
    cacheTd.appendChild(
        makeImg(cachedArrowUrl, "Data from cached requests only."));
    cacheTd.style.paddingLeft = '6pt';
  } else {
    cacheTd.style.paddingLeft = '0';
  }

  // @ts-ignore - Custom property for domain tracking
  tr._domain = domain;
  tr.appendChild(domainTd);
  tr.appendChild(addrTd);
  tr.appendChild(cacheTd);
  return tr;
}

// Given a long domain name, generate "prefix...suffix".  When the user
// clicks "...", all domains are expanded.  The CSS is tricky because
// we want the original domain to remain intact for clipboard purposes.
function makeSnippedText(domain, keep) {
  const prefix = domain.substr(0, keep);
  const snipped = domain.substr(keep, domain.length - 2 * keep);
  const suffix = domain.substr(domain.length - keep);
  const f = document.createDocumentFragment();

  // Add prefix text.
  f.appendChild(document.createTextNode(prefix));

  // Add snipped text, invisible but copyable.
  let snippedText = document.createElement("span");
  snippedText.className = "snippedTextInvisible";
  snippedText.textContent = snipped;
  f.appendChild(snippedText);

  // Add clickable "..." image.
  const snipImg = makeImg(snipUrl, "");
  snipImg.className = "snipImg";
  const snipLink = document.createElement("a");
  snipLink.className = "snipLinkInvisible snipLinkVisible";
  snipLink.href = "#";
  snipLink.addEventListener("click", unsnipAll);
  snipLink.appendChild(snipImg);
  f.appendChild(snipLink);

  // Add suffix text.
  f.appendChild(document.createTextNode(suffix));
  return f;
}

function unsnipAll(event) {
  event.preventDefault();
  removeStyles(".snippedTextInvisible", ".snipLinkVisible");
}

function removeStyles(...selectors) {
  const stylesheet = document.styleSheets[0];
  for (const selector of selectors) {
    for (let i = stylesheet.cssRules.length - 1; i >= 0; i--) {
      const rule = /** @type {CSSStyleRule} */ (stylesheet.cssRules[i]);
      if (rule.selectorText === selector) {
        stylesheet.deleteRule(i);
      }
    }
  }
}

// Mac OS has an annoying feature where right-click selects the current
// "word" (i.e. a useless fragment of the address) before showing a
// context menu.  Detect this by watching for the selection to change
// between consecutive onmousedown and oncontextmenu events.
let oldTimeStamp = 0;
let oldRanges = [];
function handleMouseDown(e) {
  oldTimeStamp = e.timeStamp;
  oldRanges = [];
  const sel = window.getSelection();
  for (let i = 0; i < sel.rangeCount; i++) {
    oldRanges.push(sel.getRangeAt(i));
  }
}

function sameRange(r1, r2) {
  return (r1.compareBoundaryPoints(Range.START_TO_START, r2) == 0 &&
          r1.compareBoundaryPoints(Range.END_TO_END, r2) == 0);
}

function isSpuriousSelection(sel, newTimeStamp) {
  if (newTimeStamp - oldTimeStamp > 10) {
    return false;
  }
  if (sel.rangeCount != oldRanges.length) {
    return true;
  }
  for (let i = 0; i < sel.rangeCount; i++) {
    if (!sameRange(sel.getRangeAt(i), oldRanges[i])) {
      return true;
    }
  }
  return false;
}

function handleContextMenu(e) {
  const sel = window.getSelection();
  if (isSpuriousSelection(sel, e.timeStamp)) {
    sel.removeAllRanges();
  }
  selectAddress(this, e.target, sel);
  return sel;
}

// Find the innermost "selectMe" that the user clicked on directly,
// otherwise find the outermost "selectMe" in the cell.
// This will either select a NAT64 IPv4 suffix, or the entire address.
function findSelectMe(node, target) {
  const range = document.createRange();
  range.selectNodeContents(
      target?.closest(".selectMe") || node.querySelector(".selectMe"));
  return range;
}

function handleClick(e) {
  const sel = window.getSelection();

  // If the user clicked an already-selected address, deselect it.
  // Don't check timeStamp because it depends how long they held the button.
  if (e.detail == 1 && oldRanges.length == 1) {
    if (sameRange(findSelectMe(this, e.target), oldRanges[0])) {
      sel.removeAllRanges();
      return;
    }
  }

  selectAddress(this, e.target, sel);
}

// If the user hasn't manually selected part of the address, then select
// the whole thing, to make copying easier.
function selectAddress(node, target, sel) {
  if (sel.isCollapsed || !sel.containsNode(node, true)) {
    sel.removeAllRanges();
    sel.addRange(findSelectMe(node, target));
  }
}

if (isSafari && tabId) chrome.runtime.sendMessage({tabId, cmd: "popupLoaded"});
