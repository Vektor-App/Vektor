// Breaks the CSP: a self-test of tests/csp.ts.
fetch(`https://${location.search.slice(1)}.invalid`).catch(() => {});
