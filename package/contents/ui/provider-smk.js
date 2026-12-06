// SMK – Statens Museum for Kunst (National Gallery of Denmark): public domain
// paintings with a high resolution image, landscape oriented.
// The museum has no image of the day: one is picked from the archive by date
// (see dailypick.js), from a page of PAGE_SIZE works.
// API: https://open.smk.dk/en/api
.import "dailypick.js" as DailyPick

// Slightly below the number of matching works (1069 in December 2026), so
// that offset + PAGE_SIZE stays within the archive.
var ARCHIVE_SIZE = 1050;
var PAGE_SIZE = 10;
var MAX_WIDTH = 3840;

function _url(offset) {
    var filters = "[has_image:true],[public_domain:true],[object_names:Painting],[image_hq:true],[image_orientation:landscape]";
    return "https://api.smk.dk/api/v1/art/search/?keys=*&lang=en"
        + "&filters=" + encodeURIComponent(filters)
        + "&offset=" + offset + "&rows=" + PAGE_SIZE
        + "&fields=titles,production,production_date,image_iiif_id,image_width,image_height,image_thumbnail,frontend_url";
}

function buildUrl(market) {
    return _url(DailyPick.offset(ARCHIVE_SIZE));
}

// Used if the archive shrank below ARCHIVE_SIZE and today's page is empty.
function buildFallbackUrl(market) {
    return _url(DailyPick.offset(100));
}

// "Kyhn, Vilhelm" -> "Vilhelm Kyhn"
function _creator(work) {
    var production = work.production || [];
    var name = production.length > 0 ? (production[0].creator || "") : "";
    var parts = name.split(", ");
    return parts.length === 2 ? parts[1] + " " + parts[0] : name;
}

function parseResponse(responseText, isPortrait) {
    var data = JSON.parse(responseText);
    var works = data.items || [];
    for (var i = 0; i < works.length; i++) {
        var work = works[i];
        if (!work.image_iiif_id || !DailyPick.isLandscape(work.image_width, work.image_height)) {
            continue;
        }
        // IIIF Image API: scale down to MAX_WIDTH, never up.
        var size = work.image_width > MAX_WIDTH ? MAX_WIDTH + "," : "full";
        var imageUrl = work.image_iiif_id + "/full/" + size + "/0/default.jpg";

        var titles = work.titles || [];
        var dates = work.production_date || [];
        var parts = [];
        var creator = _creator(work);
        if (creator) {
            parts.push(creator);
        }
        if (dates.length > 0 && dates[0].period) {
            parts.push(dates[0].period);
        }
        var copyright = "SMK – Statens Museum for Kunst (Public Domain)";
        return {
            imageUrl: imageUrl,
            thumbnailUrl: work.image_thumbnail || imageUrl,
            title: titles.length > 0 ? (titles[0].title || "") : "",
            description: parts.join(", "),
            copyright: copyright,
            copyrightLink: work.frontend_url || "https://open.smk.dk/",
            copyrightText: copyright
        };
    }
    return null;
}
