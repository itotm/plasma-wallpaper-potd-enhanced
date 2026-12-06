import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols 2.0 as KQuickControls
import "utils.js" as Utils
import "providers.js" as Providers

Item {
    id: root

    property var configDialog
    property var wallpaperConfiguration
    property bool cfg_RefetchSignal
    property string cfg_currentWallpaperThumbnail
    property string cfg_Market
    property string cfg_Provider
    property string cfg_LastTitle
    property string cfg_LastDescription
    property string cfg_LastParsedCopyright
    property string cfg_LastCopyrightLink
    property string cfg_CachedImageUrl
    property bool cfg_ShowOverlay
    property string cfg_OverlayPosition
    property bool cfg_EnableHourlyRefresh

    property string previewThumbnail: ""
    property string previewTitle: ""
    property string previewDescription: ""
    property string previewParsedCopyright: ""
    property string previewCopyrightLink: ""
    property bool hasPreview: false

    property bool isFetchingPreview: false
    property bool _refetchToggled: false
    // Incremented by every preview fetch: callbacks of an older fetch (e.g.
    // the previous provider, answering late) are ignored.
    property int _previewGeneration: 0

    readonly property string currentThumbnailSource: hasPreview
        ? previewThumbnail
        : (wallpaperConfiguration
            ? (wallpaperConfiguration.currentWallpaperThumbnail || "")
            : cfg_currentWallpaperThumbnail)
    readonly property string currentTitle: hasPreview
        ? previewTitle
        : (wallpaperConfiguration
            ? (wallpaperConfiguration.LastTitle || "")
            : cfg_LastTitle)
    readonly property string currentDescription: hasPreview
        ? previewDescription
        : (wallpaperConfiguration
            ? (wallpaperConfiguration.LastDescription || "")
            : cfg_LastDescription)
    readonly property string currentParsedCopyright: hasPreview
        ? previewParsedCopyright
        : (wallpaperConfiguration
            ? (wallpaperConfiguration.LastParsedCopyright || "")
            : cfg_LastParsedCopyright)
    readonly property string currentCopyrightLink: hasPreview
        ? previewCopyrightLink
        : (wallpaperConfiguration
            ? (wallpaperConfiguration.LastCopyrightLink || "")
            : cfg_LastCopyrightLink)

    // Flip RefetchSignal so that pressing Apply always reaches the wallpaper,
    // even when the preview fetch below fails: otherwise a provider/region
    // change made while the network is down is silently dropped, because
    // main.qml skips its refresh when it has already fetched today.
    // Always the opposite of the stored value: repeated previews do not cancel
    // out, and after an Apply (which stores it) the next preview flips it
    // again, so every Apply of the same dialog session reaches the wallpaper.
    function _armRefetchSignal() {
        if (wallpaperConfiguration) {
            cfg_RefetchSignal = !wallpaperConfiguration.RefetchSignal;
            return;
        }
        // No stored configuration to compare with: flip once per session.
        if (_refetchToggled)
            return;
        cfg_RefetchSignal = !cfg_RefetchSignal;
        _refetchToggled = true;
    }

    function fetchPreview() {
        _armRefetchSignal();
        var provider = cfg_Provider;
        var market = cfg_Market;
        if (!market || market === "") {
            market = Utils.detectMarket();
        }

        // Forget the previous preview before starting: if this fetch fails,
        // Apply must not reuse the image URL (or the caption) of the provider
        // or region selected before.
        _previewGeneration++;
        hasPreview = false;
        cfg_CachedImageUrl = "";
        syncMetadata();

        isFetchingPreview = true;
        var url = Providers.buildUrl(provider, market);
        console.log("PotD Enhanced config: Fetching preview from " + provider + ": " + url);
        _fetchPreviewFromUrl(provider, market, url, false, _previewGeneration);
    }

    function _applyPreviewResult(result) {
        previewThumbnail = result.thumbnailUrl;
        previewTitle = result.title;
        previewDescription = result.description;
        previewParsedCopyright = result.copyright;
        previewCopyrightLink = result.copyrightLink;
        hasPreview = true;

        cfg_currentWallpaperThumbnail = result.thumbnailUrl;
        cfg_LastTitle = result.title;
        cfg_LastDescription = result.description;
        cfg_LastParsedCopyright = result.copyright;
        cfg_LastCopyrightLink = result.copyrightLink;
        cfg_CachedImageUrl = result.imageUrl || "";
        isFetchingPreview = false;
    }

    // Final failure of a preview fetch: keep showing the stored metadata.
    function _previewFailed() {
        isFetchingPreview = false;
        syncMetadata();
    }

    // Tries the provider's fallback URL; returns false if it has none.
    function _tryPreviewFallback(provider, market, generation, why) {
        var fallbackUrl = Providers.buildFallbackUrl(provider, market);
        if (!fallbackUrl)
            return false;
        console.log("PotD Enhanced config: " + why + ", trying fallback: " + fallbackUrl);
        _fetchPreviewFromUrl(provider, market, fallbackUrl, true, generation);
        return true;
    }

    function _fetchPreviewFromUrl(provider, market, url, isFallback, generation) {
        Utils.httpGet(url, function(responseText) {
            if (generation !== _previewGeneration)
                return;
            try {
                var result = isFallback
                    ? Providers.parseFallbackResponse(provider, responseText, false)
                    : Providers.parseResponse(provider, responseText, false);
                if (!result) {
                    if (!isFallback && _tryPreviewFallback(provider, market, generation, "No result from primary"))
                        return;
                    _previewFailed();
                    return;
                }
                _applyPreviewResult(result);
            } catch (e) {
                console.log("PotD Enhanced config: Preview parse error: " + e);
                if (!isFallback && _tryPreviewFallback(provider, market, generation, "Parse failed"))
                    return;
                _previewFailed();
            }
        }, function(errorText) {
            if (generation !== _previewGeneration)
                return;
            console.log("PotD Enhanced config: Preview fetch failed: " + errorText);
            if (!isFallback && _tryPreviewFallback(provider, market, generation, "Primary failed"))
                return;
            _previewFailed();
        });
    }

    property bool _syncing: false

    function syncMetadata() {
        if (_syncing || !wallpaperConfiguration || hasPreview)
            return;

        _syncing = true;
        cfg_currentWallpaperThumbnail = wallpaperConfiguration.currentWallpaperThumbnail || "";
        cfg_LastTitle = wallpaperConfiguration.LastTitle || "";
        cfg_LastDescription = wallpaperConfiguration.LastDescription || "";
        cfg_LastParsedCopyright = wallpaperConfiguration.LastParsedCopyright || "";
        cfg_LastCopyrightLink = wallpaperConfiguration.LastCopyrightLink || "";
        _syncing = false;
    }

    function openCopyrightLink() {
        if (currentCopyrightLink && currentCopyrightLink !== "")
            Qt.openUrlExternally(currentCopyrightLink);
    }

    implicitWidth: parent ? parent.width : 0
    implicitHeight: parent ? parent.height : 0

    Component.onCompleted: {
        if (!wallpaperConfiguration) {
            if (configDialog && configDialog.configuration)
                wallpaperConfiguration = configDialog.configuration;
            else if (typeof wallpaper !== "undefined" && wallpaper && wallpaper.configuration)
                wallpaperConfiguration = wallpaper.configuration;
        }
        if (!cfg_Market || cfg_Market === "")
            cfg_Market = Utils.detectMarket();
        if (!cfg_Provider || cfg_Provider === "")
            cfg_Provider = "bing";
        syncMetadata();
    }

    onConfigDialogChanged: {
        if (!wallpaperConfiguration && configDialog && configDialog.configuration)
            wallpaperConfiguration = configDialog.configuration;
        syncMetadata();
    }

    ScrollView {
        id: scrollView
        clip: true
        ScrollBar.vertical.policy: ScrollBar.AlwaysOn
        ScrollBar.horizontal.policy: ScrollBar.AsNeeded

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: Kirigami.Units.smallSpacing
            leftMargin: Kirigami.Units.smallSpacing
            rightMargin: Kirigami.Units.smallSpacing
        }

        Kirigami.FormLayout {
            id: formLayout
            width: scrollView.width
                - (scrollView.ScrollBar.vertical.visible
                    ? scrollView.ScrollBar.vertical.width + Kirigami.Units.smallSpacing
                    : 0)
                - Kirigami.Units.largeSpacing

            ComboBox {
                id: providerInput
                Kirigami.FormData.label: i18n("Provider:")
                textRole: "text"
                valueRole: "value"
                model: [
                    { text: "Bing", value: "bing" },
                    { text: "Chandra X-ray Observatory", value: "chandra" },
                    { text: "Cleveland Museum of Art", value: "cleveland" },
                    { text: "DSCOVR Earth", value: "dscovr" },
                    { text: "EU Space IotD", value: "euspace" },
                    { text: "ESA Hubble PotM", value: "hubble" },
                    { text: "ESA Webb PotM", value: "webb" },
                    { text: "ESO PotW", value: "eso" },
                    { text: "GOES-East Earth (GOES-19)", value: "goeseast" },
                    { text: "GOES-West Earth (GOES-18)", value: "goeswest" },
                    { text: "NASA APoD", value: "nasa" },
                    { text: "NASA Earth Observatory IotD", value: "earthobservatory" },
                    { text: "NASA IotD", value: "nasaiotd" },
                    { text: "NOIRLab IotW", value: "noirlab" },
                    { text: "SDO Sun", value: "sdo" },
                    { text: "SMK – National Gallery of Denmark", value: "smk" },
                    { text: "Spotlight", value: "spotlight" },
                    { text: "Wikimedia Commons", value: "wikimedia" },
                    { text: "Wikimedia Commons Animals", value: "commonsanimals" },
                    { text: "Wikimedia Commons Architecture", value: "commonsarchitecture" },
                    { text: "Wikimedia Commons Landscapes", value: "commonslandscapes" },
                    { text: "Wikimedia Commons Plants", value: "commonsplants" }
                ]
                Component.onCompleted: {
                    var index = indexOfValue(cfg_Provider);
                    if (index < 0) {
                        // Provider no longer available (e.g. "bpod", removed
                        // in 1.7): switch to the default instead of showing an
                        // empty selection.
                        cfg_Provider = "bing";
                        index = indexOfValue(cfg_Provider);
                    }
                    currentIndex = index;
                }
                onActivated: {
                    cfg_Provider = currentValue;
                    hasPreview = false;
                    fetchPreview();
                }
            }

            ComboBox {
                id: marketInput
                visible: cfg_Provider === "bing" || cfg_Provider === "spotlight"
                Kirigami.FormData.label: i18n("Region:")
                textRole: "text"
                valueRole: "value"
                model: [
                    { text: "Deutsch (Deutschland)", value: "de-DE" },
                    { text: "English (Australia)", value: "en-AU" },
                    { text: "English (Canada)", value: "en-CA" },
                    { text: "English (Great Britain)", value: "en-GB" },
                    { text: "English (India)", value: "en-IN" },
                    { text: "English (New Zealand)", value: "en-NZ" },
                    { text: "English (United States)", value: "en-US" },
                    { text: "Español (España)", value: "es-ES" },
                    { text: "Français (Canada)", value: "fr-CA" },
                    { text: "Français (France)", value: "fr-FR" },
                    { text: "Italiano (Italia)", value: "it-IT" },
                    { text: "Português (Brasil)", value: "pt-BR" },
                    { text: "中文 (中国)", value: "zh-CN" },
                    { text: "日本語 (日本)", value: "ja-JP" }
                ]
                Component.onCompleted: {
                    var market = cfg_Market;
                    if (!market || market === "")
                        market = Utils.detectMarket();
                    currentIndex = indexOfValue(market);
                }
                onActivated: {
                    cfg_Market = currentValue;
                    hasPreview = false;
                    fetchPreview();
                }
            }

            Item {
                implicitHeight: 160 + 2 * Kirigami.Units.gridUnit
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.gridUnit
                Layout.bottomMargin: Kirigami.Units.gridUnit
                visible: currentThumbnailSource !== ""

                Row {
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.ShadowedRectangle {
                        id: imageContainer
                        height: 160
                        width: 250
                        radius: 8
                        shadow.size: 15
                        shadow.color: Qt.rgba(0, 0, 0, 0.2)
                        shadow.yOffset: 2
                        Kirigami.Theme.colorSet: Kirigami.Theme.View
                        Kirigami.Theme.inherit: false
                        color: Providers.isFullDisk(cfg_Provider)
                            ? "black"
                            : Kirigami.Theme.alternateBackgroundColor

                        Image {
                            id: currentWallpaper
                            anchors.fill: parent
                            anchors.margins: 5
                            fillMode: Providers.isFullDisk(cfg_Provider)
                                ? Image.PreserveAspectFit
                                : Image.PreserveAspectCrop
                            source: currentThumbnailSource
                            asynchronous: true
                            cache: true
                            smooth: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: isFetchingPreview
                                ? Qt.BusyCursor
                                : (currentCopyrightLink !== ""
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor)
                            onClicked: if (!isFetchingPreview) openCopyrightLink()
                        }
                    }

                    Button {
                        id: refreshButton
                        visible: cfg_Provider === "spotlight"
                        icon.name: "view-refresh"
                        display: Button.IconOnly
                        anchors.verticalCenter: parent.verticalCenter
                        ToolTip.text: i18n("Refresh Image")
                        ToolTip.visible: hovered
                        onClicked: fetchPreview()
                    }
                }
            }

            Label {
                Kirigami.FormData.label: i18n("Title:")
                text: currentTitle
                font.bold: true
                visible: currentTitle !== ""
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
                Layout.fillWidth: true
            }

            Label {
                Kirigami.FormData.label: i18n("Description:")
                text: currentDescription
                visible: currentDescription !== ""
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.maximumWidth: 250
            }

            Label {
                Kirigami.FormData.label: i18n("Copyright:")
                text: currentParsedCopyright
                visible: currentParsedCopyright !== ""
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.maximumWidth: 250
            }

            Item {
                Kirigami.FormData.isSection: true
                Kirigami.FormData.label: i18n("Overlay")
            }

            CheckBox {
                id: showOverlayCheckbox
                Kirigami.FormData.label: i18n("Show Overlay:")
                text: i18n("Display title and description on wallpaper")
                checked: cfg_ShowOverlay
                onToggled: cfg_ShowOverlay = checked
            }

            ComboBox {
                id: overlayPositionInput
                Kirigami.FormData.label: i18n("Position:")
                enabled: cfg_ShowOverlay
                textRole: "text"
                valueRole: "value"
                model: [
                    { text: i18n("Top Left"), value: "top-left" },
                    { text: i18n("Top Right"), value: "top-right" },
                    { text: i18n("Bottom Left"), value: "bottom-left" },
                    { text: i18n("Bottom Right"), value: "bottom-right" }
                ]
                Component.onCompleted: currentIndex = indexOfValue(cfg_OverlayPosition)
                onActivated: cfg_OverlayPosition = currentValue
            }

            Item {
                implicitHeight: Kirigami.Units.gridUnit
            }

            Item {
                Kirigami.FormData.isSection: true
                Kirigami.FormData.label: i18n("Auto Refresh")
            }

            CheckBox {
                id: hourlyRefreshCheckbox
                Kirigami.FormData.label: i18n("Enable Hourly Refresh:")
                text: i18n("Automatically refresh image every hour")
                checked: cfg_EnableHourlyRefresh || false
                onToggled: cfg_EnableHourlyRefresh = checked
                enabled: Providers.supportsHourlyRefresh(cfg_Provider)
                ToolTip.text: i18n("Only available for Spotlight, DSCOVR, GOES and SDO providers")
                ToolTip.visible: hovered
            }

            Item {
                implicitHeight: Kirigami.Units.gridUnit
            }
        }
    }

    Connections {
        target: wallpaperConfiguration
        function onValueChanged(key, value) {
            if (key === "LastTitle" || key === "LastDescription" ||
                key === "LastParsedCopyright" || key === "LastCopyrightLink" ||
                key === "currentWallpaperThumbnail")
                syncMetadata();
        }
    }
}
