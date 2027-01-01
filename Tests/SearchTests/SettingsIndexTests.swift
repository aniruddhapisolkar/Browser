import XCTest
@testable import Search

@MainActor
final class SettingsIndexTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    func testIdsAreUniqueAndEveryGroupAndParentIsReal() {
        let ids = Set(SettingsIndex.items.map(\.id))
        XCTAssertEqual(ids.count, SettingsIndex.items.count)
        for item in SettingsIndex.items {
            XCTAssertNotNil(SettingsIndex.group(item.group), item.id)
            XCTAssertLessThanOrEqual(item.detail.count, 90, item.id)
            if let parent = item.parent { XCTAssertTrue(ids.contains(parent), "\(item.id) -> \(parent)") }
            if let within = item.within { XCTAssertTrue(ids.contains(within), "\(item.id) -> \(within)") }
        }
    }

    func testMarkdownPreviewsAreAlwaysOnAndHiddenFromSettings() {
        XCTAssertFalse(SettingsIndex.find("markdown").contains { $0.id == "markdown.local" })
        XCTAssertNil(SettingsIndex.item("markdown.local"))
    }

    func testRemovedGeneralAndWhatsNewSettingsStayAbsent() {
        let removed = [
            "mail.default", "icloud", "icloud.erase", "handoff", "sync", "quit.confirm",
            "downloads.folder", "downloads.rememberFolder", "downloads.extras",
            "markdown.local", "downloads.button", "downloads.screenshots",
            "downloads.icons", "downloads.speed", "news.note", "about.notes",
        ]
        for id in removed {
            XCTAssertNil(SettingsIndex.item(id), "\(id) should be removed")
        }
        XCTAssertEqual(SettingsIndex.item("downloads.ask")?.within, nil)
        XCTAssertEqual(SettingsIndex.item("downloads.ask")?.group, "downloads")
        XCTAssertEqual(SettingsIndex.item("downloads.twice")?.within, nil)
        XCTAssertEqual(SettingsIndex.item("downloads.twice")?.advanced, true)
    }

    func testAllRemovedAndInvisiblyEnabledItemsAreAbsentFromSettings() {
        let absent = [
            // Themes
            "home.theme",
            // Appearance
            "pages.dusk", "inspector.colors", "inspector.chrome", "inspector.dark",
            "sidebar.icons.crossMiddle", "sidebar.icons.crossEvery",
            "fold.loadingLine", "address.pageColour",
            "bookmarks.bar", "bookmarks.side", "bookmarks.side.reuse", "bookmarks.newTabOnly", "bookmarks.extras",
            "window.column", "sidebar.slides", "sidebar.liveReflow", "fold.saysOpenedBehind",
            "sidebar.foldButton", "sidebar.narrowIcons", "sidebar.narrowIcons.helm",
            "sidebar.foldIcons", "sidebar.icons.pills", "sidebar.foldStays",
            "layout.cardsFullScreen", "sidebar.floating", "window.squareFolded",
            "window.lightsFullScreen", "window.menuBarOver", "sidebar.doorsUp",
            "sidebar.evenHelm", "sidebar.still", "sidebar.arc", "extensions.atAddress",
            "sidebar.expandPlayers", SpotifyPlayer.settingKey, SpotifyRowStyle.key,
            "extensions.atTop", "scrollbars.fade", "buttons.shown", "helm.shown", "foot.shown",
            "motion.extras", "motion.downloads", "motion.snappySpaces", "motion.instant",
            // Tabs
            "tabs.newRowTop", "tabs.privateWindow", "tabs.newPrivate", "tabs.newEveryTime",
            "tabs.newAfterCurrent", "tabs.groupCommandLinks", "home.tiles",
            "tabs.closeGoesBack", "tabs.closeAfterApp", "tabs.address",
            "tabs.closeShortcut", "tabs.closeGroupedTabs", "tabs.keepWindow",
            "tabs.closeWindowWithPage", "tabs.closeUnderField",
            "tabs.switcher", "tabs.switcherBehindFirst", "tabs.switcherLeavesOutPins",
            "tabs.keysLeaveOutPins", "tabs.numberStays",
            "tabs.marks", "tabs.sleep.dim", "tabs.sleep.dimWaitingPins", "tabs.keepAwakeRing",
            "pins.colours", "tabs.memory", "tabs.shortcuts", "tabs.groupColourBelow",
            "tabs.pullRequestStatus", "tabs.tidy",
            // Browsing
            "search.suggest", "links.little.tabs", "float.style", YouTubePiPSkip.key,
            "media.click", "translate.target", "translate.automatic",
            "search.shift", "field.top", "fullscreen.keepsWindow", "fullscreen.escapeTwice",
            // Spaces & Pins
            "arc.setup", "arc.import", "profiles", "profiles.extensions", "profiles.oneWindow",
            "pins.meetings", "start.fresh", "spaces.extras", "spaces.commandNumbers",
            "spaces.buttons", "spaces.dots", "spaces.plus", "spaces.buttons.everyProfile",
            "spaces.heading", "spaces.wrap", "spaces.spread", "spaces.spreadPages",
            "links.ask", "pins.sameTab", "pins.clicks", "pins.slash", "pins.commandNewTab",
            "pins.linksNewTab", "pins.crossDeletes", "pins.folderPeek", "tabs.preview",
            "pins.folderKeepsOpen", "field.extras", "field.window", "newtab.high",
            "field.bookmarksAfter", "newtab.arc",
            // Passwords
            "passwords.save", "passwords.fill", "passwords.messages", "passkeys",
            "passwords.apple", "passwords.generate", "passwords.apple.keep", "passwords.apple.save",
            // Privacy
            "shield", "sites.keep", "privacy.clickIDs", "privacy.gpc", "privacy.httpsFirst",
            // Extensions
            "extensions.safariApps",
            // Keyboard & Mouse
            "peek.split", "links.peek.stays", "links.peek.mission", "links.optionSplit",
            "split.controls", "tabs.dropOnto", "tabs.splitRow",
            // Updates
            "updates.version", "updates.auto", "updates.notice",
            // WebMIDI & Spaces sign-ins
            "sites.midi", "signins.manage",
            // Appearance & Tabs pass 2
            "address.floatingOnCommand", "address.floatingOnClick",
            "address.paneToolbars", "address.panelBeside", "address.panelToolbar",
            "tabs.newPlace", "tabs.sleep.selfSaving", "panel.keeps", "tabs.close.after",
            "tabs.click", "tabs.copySelectedAddresses", "tabs.clickKeepsName",
            "tabs.clickRenames", "tabs.doubleClickTitleBar",
            "tabs.mirror", "tabs.livePages", "tabs.outPinless",
            "bookmarks.iconsOnly", "window.glass.pages",
        ]
        for id in absent {
            XCTAssertNil(SettingsIndex.item(id), "\(id) should be absent")
        }
        XCTAssertNil(SettingsIndex.group("updates"))
    }

    func testLockedDefaultsMatchUserChoices() {
        let prefs = Preferences()
        // Pickers / enum removals
        XCTAssertEqual(Look.allCases, [.light, .dark])
        XCTAssertEqual(TabsLayout.allCases, [.top, .left, .icons])
        XCTAssertEqual(SidebarPosition.allCases, [.left])
        XCTAssertEqual(PinCorner.allCases, [.rounded, .round])
        XCTAssertEqual(prefs.floatStyle, .search)
        XCTAssertEqual(prefs.autoplay, .never)
        XCTAssertFalse(prefs.startsFresh)
        XCTAssertEqual(prefs.translateTarget, "")
        XCTAssertTrue(prefs.automaticTranslation)
        // Green (invisibly enabled)
        XCTAssertTrue(prefs.iconCrossInMiddle)
        XCTAssertTrue(prefs.iconCrossOnEvery)
        XCTAssertTrue(prefs.sideBookmarksReuse)
        XCTAssertTrue(prefs.slidesColumn)
        XCTAssertFalse(prefs.liveReflow, "the page only reflows at its final width")
        XCTAssertTrue(prefs.saysOpenedBehind)
        XCTAssertTrue(prefs.foldButton)
        XCTAssertTrue(prefs.narrowsToIcons)
        XCTAssertTrue(prefs.stripHelm)
        XCTAssertTrue(prefs.extensionsAtTop)
        XCTAssertTrue(prefs.scrollbarsFade)
        XCTAssertTrue(prefs.animatesDownloads)
        XCTAssertTrue(prefs.snappySpaces)
        XCTAssertTrue(prefs.privateTabsInSeparateWindow)
        XCTAssertTrue(prefs.closeGoesBack)
        XCTAssertTrue(prefs.closesLeftoverTabs)
        XCTAssertTrue(prefs.showsAddress)
        XCTAssertTrue(prefs.dimsSleepingTabs)
        XCTAssertTrue(prefs.showsTabMemory)
        XCTAssertTrue(prefs.tidiesTitles)
        XCTAssertTrue(prefs.linksFindTabs)
        XCTAssertTrue(prefs.pinFolderPeek)
        XCTAssertTrue(prefs.savesPasswords)
        XCTAssertTrue(prefs.fillsPasswords)
        XCTAssertTrue(prefs.offersMessageCodes)
        XCTAssertTrue(prefs.shielded)
        XCTAssertFalse(prefs.keepsSignIns)
        XCTAssertTrue(prefs.removesClickIDs)
        XCTAssertTrue(prefs.sendsPrivacySignal)
        XCTAssertTrue(prefs.triesHTTPSFirst)
        XCTAssertTrue(prefs.detectsCaptivePortals)
        XCTAssertTrue(prefs.peekStays)
        XCTAssertTrue(prefs.splitControls)
        XCTAssertTrue(prefs.splitsOnDrop)
        XCTAssertTrue(prefs.splitsSideBySide)
        XCTAssertFalse(prefs.hidesBack)
        XCTAssertFalse(prefs.hidesForward)
        XCTAssertFalse(prefs.hidesReload)
        XCTAssertFalse(prefs.hidesNewTabRow)
        XCTAssertFalse(prefs.hidesExtensionsDoor)
        XCTAssertFalse(prefs.hidesBookmarksDoor)
        // Red (removed)
        XCTAssertTrue(prefs.hidesProfileDoor)
        XCTAssertFalse(prefs.showsLoadingLine)
        XCTAssertFalse(prefs.pageColourAddress)
        XCTAssertFalse(prefs.inspectorChrome)
        XCTAssertFalse(prefs.inspectorDark)
        XCTAssertFalse(prefs.showsSpotifyPlayer)
        XCTAssertFalse(prefs.expandPlayers)
        XCTAssertFalse(prefs.instantMotion)
        XCTAssertFalse(prefs.passkeys)
        XCTAssertFalse(prefs.applePasswords)
        XCTAssertFalse(prefs.showsMeetingCountdown)
        XCTAssertFalse(prefs.peekMissionControl)
        XCTAssertFalse(prefs.optionClickSplits)
        XCTAssertFalse(prefs.engineSuggests)
        XCTAssertFalse(prefs.floatYouTubeSkipAd)
        XCTAssertFalse(prefs.returnTakesTop)
        XCTAssertFalse(prefs.keepsWindow)
        XCTAssertFalse(prefs.escapeTwice)
        XCTAssertFalse(prefs.glassPages)
        // Appearance & Tabs pass 2
        XCTAssertFalse(prefs.floatingAddressOnCommand)
        XCTAssertFalse(prefs.floatingAddressOnClick)
        XCTAssertTrue(prefs.paneToolbars)
        XCTAssertTrue(prefs.panelToolbarBeside)
        XCTAssertTrue(prefs.panelToolbar)
        XCTAssertFalse(prefs.keepsPanelSite)
        XCTAssertEqual(prefs.tabLife, .never)
        XCTAssertFalse(prefs.tabClickRenames)
        XCTAssertFalse(prefs.tabRowDoubleClickLikeTitleBar)
        XCTAssertFalse(prefs.mirrorsTabs)
        XCTAssertFalse(prefs.movesLivePages)
        XCTAssertFalse(prefs.tabsOutPinless)
        XCTAssertEqual(prefs.newTabPlace, .next)
        XCTAssertTrue(prefs.sleepsSelfSaving)
        XCTAssertTrue(prefs.copiesSelectedTabAddresses)
        XCTAssertTrue(prefs.tabClickKeepsName)
    }

    /// A line that only counts with a switch on sits right under that
    /// switch, not in a row further down or under Advanced (#2938).
    func testLinesSitUnderTheSwitchTheyNeed() {
        for (line, row) in ["window.glass.style": "window.glass", "window.glass.clear": "window.glass",
                            "window.glass.grain": "window.glass"] {
            XCTAssertEqual(SettingsIndex.item(line)?.within, row, line)
            XCTAssertEqual(SettingsIndex.item(row)?.advanced, false, row)
        }
    }

    func testKeptSettingsStayPresent() {
        for id in [
            "look", "tabs.layout", "sidebar.hides", "layout.cards", "address.shown",
            "window.glass", "sidebar.roomy", "tabs.highContrast",
            "tabs.sleep", "tabs.lazy", "tabs.clearKeepsFront",
            "search.engine", "search.keywords", "links.little", "float.own",
            "pageZoom", "pages.extras", "pages.120", "spaces", "pins.list", "newtab.floating",
            "passwords.open", "passwords.fill.prove", "contacts.fill",
            "notifications.ask", "privacy.forget", "clear.history", "clear.cookies", "clear.cache",
            "links.peek", "mouse.habits", "launcher.on",
        ] {
            XCTAssertNotNil(SettingsIndex.item(id), "\(id) should remain")
        }
        XCTAssertNil(SettingsIndex.item("passwords.fill.prove")?.parent)
        XCTAssertNil(SettingsIndex.item("tabs.clearKeepsFront")?.within)
    }
}
