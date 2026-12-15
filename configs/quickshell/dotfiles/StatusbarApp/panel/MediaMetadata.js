.pragma library

// Utilidades compartidas para los metadatos MPRIS. MPRIS entrega cadenas
// Unicode ya decodificadas; aquí solo se limpian caracteres de control, se
// normaliza la composición Unicode y se resuelven entidades HTML que algunos
// clientes incluyen en el título. Los caracteres japoneses se conservan tal
// cual y el resto de idiomas mantiene su forma visual.

function codePoint(value, radix) {
    const number = parseInt(value, radix)
    if (!isFinite(number) || number < 0 || number > 0x10ffff)
        return ""
    return String.fromCodePoint(number)
}

function decodeEntities(text) {
    return text
        .replace(/&#x([0-9a-f]+);/gi, function(_, hex) {
            return codePoint(hex, 16)
        })
        .replace(/&#([0-9]+);/g, function(_, dec) {
            return codePoint(dec, 10)
        })
        .replace(/&quot;/gi, "\"")
        .replace(/&apos;/gi, "'")
        .replace(/&lt;/gi, "<")
        .replace(/&gt;/gi, ">")
        .replace(/&amp;/gi, "&")
}

function cleanText(value) {
    if (value === null || value === undefined)
        return ""
    let text = String(value)
    text = decodeEntities(text)
    text = text.normalize("NFC")
    text = text.replace(/\u0000/g, "")
    text = text.replace(/[\u0001-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, "")
    text = text.replace(/[\r\n\t]+/g, " ")
    return text.replace(/\s+/g, " ").trim()
}

function displayText(value, fallback) {
    const text = cleanText(value)
    return text.length > 0 ? text : (fallback || "")
}

// Caracteres japoneses (kana, kanji y radicales) más CJK en general.
const CJK_PATTERN = /[\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/

function hasCJK(value) {
    return CJK_PATTERN.test(cleanText(value))
}

// Elige la familia japonesa solo cuando el texto la necesita. Así los títulos
// en otros idiomas conservan exactamente la tipografía anterior.
function fontFamilyFor(value, latinFamily, cjkFamily) {
    return hasCJK(value) ? (cjkFamily || latinFamily) : latinFamily
}

function isFlow(identity) {
    return /(^|[^a-z0-9])flow([^a-z0-9]|$)/i.test(cleanText(identity))
}

function artworkUrl(value) {
    const url = cleanText(value)
    if (url === "")
        return ""
    if (url.indexOf("file://") === 0
            || url.indexOf("http://") === 0
            || url.indexOf("https://") === 0
            || url.indexOf("data:") === 0)
        return url
    if (url.charAt(0) === "/")
        return "file://" + url
    return url
}
