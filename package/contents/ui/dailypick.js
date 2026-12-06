.pragma library

// Helpers for providers that have no "image of the day" of their own and pick
// one from a large, stable archive instead. The pick depends only on the local
// date, so every screen, the config dialog preview and every restart on the
// same day get the same picture.

// Prime step: as long as the archive size is not a multiple of it, the picks
// cycle through every item without repeating, and consecutive days land far
// apart in the archive (neighbouring items are often by the same author).
var STEP = 7919;

function dayNumber(date) {
    return Math.floor(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000);
}

// Today's position in an archive of count items.
function offset(count, date) {
    return (dayNumber(date || new Date()) * STEP) % count;
}

// Wide enough to fill a landscape screen without heavy cropping, but not a
// panorama or a scroll (16:10 is 1.6, 16:9 is 1.78, 21:9 is about 2.4).
function isLandscape(width, height) {
    if (!(width > 0 && height > 0)) {
        return false;
    }
    var ratio = width / height;
    return ratio >= 1.25 && ratio <= 2.5;
}
