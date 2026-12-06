// Cleveland Museum of Art Open Access: CC0 paintings.
// The museum has no image of the day: one is picked from the archive by date
// (see dailypick.js). A page of PAGE_SIZE works is requested and the first
// landscape one is used.
// API: https://openaccess-api.clevelandart.org/
.import "dailypick.js" as DailyPick

// Slightly below the number of CC0 paintings with an image (3964 in
// December 2026), so that offset + PAGE_SIZE stays within the archive.
var ARCHIVE_SIZE = 3900;
var PAGE_SIZE = 20;

function _url(skip) {
    return "https://openaccess-api.clevelandart.org/api/artworks/"
        + "?cc0=1&has_image=1&type=Painting"
        + "&limit=" + PAGE_SIZE + "&skip=" + skip
        + "&fields=title,creators,culture,creation_date,url,images";
}

function buildUrl(market) {
    return _url(DailyPick.offset(ARCHIVE_SIZE));
}

// Used if the archive shrank below ARCHIVE_SIZE and today's page is empty.
function buildFallbackUrl(market) {
    return _url(DailyPick.offset(100));
}

// "Claude Monet (French, 1840–1926)" -> "Claude Monet"
function _artist(work) {
    var creators = work.creators || [];
    if (creators.length > 0 && creators[0].description) {
        return creators[0].description.replace(/\s*\(.*$/, "").trim();
    }
    var culture = work.culture || [];
    return culture.length > 0 ? culture[0] : "";
}

function parseResponse(responseText, isPortrait) {
    var data = JSON.parse(responseText);
    var works = data.data || [];
    for (var i = 0; i < works.length; i++) {
        var work = works[i];
        var images = work.images || {};
        var print = images.print;
        if (!print || !print.url || !DailyPick.isLandscape(print.width, print.height)) {
            continue;
        }
        var parts = [];
        var artist = _artist(work);
        if (artist) {
            parts.push(artist);
        }
        if (work.creation_date) {
            parts.push(work.creation_date);
        }
        var copyright = "Cleveland Museum of Art (CC0)";
        return {
            imageUrl: print.url,
            thumbnailUrl: (images.web && images.web.url) || print.url,
            title: work.title || "",
            description: parts.join(", "),
            copyright: copyright,
            copyrightLink: work.url || "https://www.clevelandart.org/open-access",
            copyrightText: copyright
        };
    }
    return null;
}
