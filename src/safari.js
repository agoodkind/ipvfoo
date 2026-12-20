"use strict";

function ipLiteralOrNull(domain) {
  let host = domain;
  if (host.startsWith("[") && host.endsWith("]")) {
    host = host.slice(1, -1);
  }
  try {
    parseIP(host);
    return host;
  } catch (e) {
    return null;
  }
}

async function observedAddress(domain) {
  if (!domain || domain.includes("://")) {
    return null;
  }
  const literal = ipLiteralOrNull(domain);
  if (literal) {
    return {address: literal};
  }
  try {
    return await browser.runtime.sendNativeMessage("", {cmd: "observedAddress", domain});
  } catch (err) {
    console.warn("observedAddress", domain, err);
    return null;
  }
}
