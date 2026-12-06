// Wikimedia Commons featured pictures of one theme (landscapes, animals,
// architecture, plants):
// a picture is picked from the category by date (see dailypick.js). Unlike
// provider-wikimedia.js (the Commons Picture of the Day), it can offer a
// single theme, always at least 3840 px wide.
// The search returns PAGE_SIZE files and the first landscape one is used:
// the search cannot filter on the aspect ratio.
.import "dailypick.js" as DailyPick
.import "provider-wikimedia.js" as WikimediaProvider

var PAGE_SIZE = 10;
var WIDTH = 3840;
var THUMB_WIDTH = 960;

// Category searched for each theme, and how many files match the search
// below (slightly less than the count in December 2026: offset + PAGE_SIZE
// stays within the results).
var THEMES = {
    "landscapes": { category: "Featured_pictures_of_landscapes", size: 3000 },
    "animals": { category: "Featured_pictures_of_animals", size: 2500 },
    "architecture": { category: "Featured_pictures_of_architecture", size: 3950 },
    "plants": { category: "Featured_pictures_of_plants", size: 800 }
};

function _url(theme, offset, market) {
    var t = THEMES[theme];
    var lang = (market || "en").split("-")[0];
    var search = "deepcategory:\"" + t.category + "\" filew:>3800 fileh:>2000 filemime:jpeg";
    return "https://commons.wikimedia.org/w/api.php?action=query&format=json&formatversion=2"
        + "&generator=search&gsrnamespace=6&gsrlimit=" + PAGE_SIZE + "&gsroffset=" + offset
        + "&gsrsearch=" + encodeURIComponent(search)
        + "&prop=imageinfo&iiprop=url|size|extmetadata&iiurlwidth=" + WIDTH
        + "&iiextmetadatafilter=ObjectName|ImageDescription|Artist|Attribution|LicenseShortName"
        + "&iiextmetadatalanguage=" + encodeURIComponent(lang);
}

function buildUrl(theme, market) {
    return _url(theme, DailyPick.offset(THEMES[theme].size), market);
}

// Used if the category shrank and today's offset is past the end.
function buildFallbackUrl(theme, market) {
    return _url(theme, DailyPick.offset(100), market);
}

function parseResponse(responseText, isPortrait) {
    var data = JSON.parse(responseText);
    var pages = (data.query && data.query.pages) || [];
    // Pages come in page id order: "index" is the rank in the search.
    pages.sort(function(a, b) { return a.index - b.index; });
    for (var i = 0; i < pages.length; i++) {
        var page = pages[i];
        var info = page.imageinfo && page.imageinfo[0];
        if (!info || !DailyPick.isLandscape(info.width, info.height)) {
            continue;
        }
        var result = WikimediaProvider.resultFromPage(page);
        result.thumbnailUrl = result.imageUrl.replace("/" + WIDTH + "px-", "/" + THUMB_WIDTH + "px-");
        return result;
    }
    return null;
}
