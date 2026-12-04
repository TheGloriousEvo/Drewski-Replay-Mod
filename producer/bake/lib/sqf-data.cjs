'use strict';

// Data pages are SQF arrays. Embedded quotes are doubled; a backslash is a
// literal character, including in a mod texture path such as folder\new.paa.
function parseData(text) {
    if (!text.includes('\\')) {
        try { return JSON.parse(text); } catch { /* Double quotes or controls inside a SQF string. */ }
    }
    const json = text.replace(/"(?:""|[^"])*"/g, token =>
        JSON.stringify(token.slice(1,-1).replaceAll('""','"')));
    return JSON.parse(json);
}
module.exports = { parseData };
