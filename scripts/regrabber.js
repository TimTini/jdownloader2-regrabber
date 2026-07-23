// Regrabber: re-add selected Download links to Linkgrabber
// Keeps package name + download folder; optionally removes old Download entries.
//
// Event Scripter trigger: Downloadlist Contextmenu Button Pressed
// Context menu button name (exact): Regrabber
//
// NOTE: Mozilla Rhino forbids top-level "return". Use if/else only.

if (name == "Regrabber") {
    var REMOVE_OLD = true;
    var links = dlSelection.getLinks();

    if (!links || links.length === 0) {
        alert("No links selected");
    } else {
        var groups = {};
        var removeIds = [];
        var skipped = 0;
        var i;
        var link;
        var url;
        var pkg;
        var pkgName;
        var folder;
        var pkgId;
        var key;
        var g;
        var k;
        var opts;
        var jobs = 0;
        var totalUrls = 0;
        var removed = 0;
        var ok;

        for (i = 0; i < links.length; i++) {
            link = links[i];
            url = link.getContentURL() || link.getPluginURL();
            if (!url) {
                skipped++;
            } else {
                removeIds.push(link.getUUID());
                pkg = link.getPackage();
                pkgName = pkg ? pkg.getName() : null;
                folder = pkg ? pkg.getDownloadFolder() : null;
                pkgId = pkg ? pkg.getUUID() : ("nolink-" + i);
                key = pkgId + "|" + (folder || "") + "|" + (pkgName || "");

                if (!groups[key]) {
                    groups[key] = {
                        urls: [],
                        packageName: pkgName,
                        destinationFolder: folder
                    };
                }
                if (groups[key].urls.indexOf(url) === -1) {
                    groups[key].urls.push(url);
                }
            }
        }

        for (k in groups) {
            if (groups.hasOwnProperty(k)) {
                g = groups[k];
                if (g.urls.length > 0) {
                    opts = {
                        links: g.urls.join("\r\n"),
                        autostart: false,
                        overwritePackagizerRules: true
                    };
                    if (g.packageName) {
                        opts.packageName = g.packageName;
                    }
                    if (g.destinationFolder) {
                        opts.destinationFolder = g.destinationFolder;
                    }
                    callAPI("linkgrabberv2", "addLinks", opts);
                    jobs++;
                    totalUrls += g.urls.length;
                }
            }
        }

        if (jobs === 0) {
            alert("No URLs to regrab" + (skipped ? ("\nSkipped: " + skipped) : ""));
        } else {
            if (REMOVE_OLD && removeIds.length > 0) {
                ok = showConfirmDialog(
                    "Remove " + removeIds.length + " old link(s) from Downloads?\n(Files on disk NOT deleted)",
                    "Yes",
                    "No"
                );
                if (ok === 0 || ok === 1) {
                    callAPI("downloadsV2", "removeLinks", removeIds, []);
                    removed = removeIds.length;
                }
            }
            alert(
                "Regrab done\n" +
                "URLs -> Linkgrabber: " + totalUrls + "\n" +
                "Packages: " + jobs + "\n" +
                "Removed old: " + removed +
                (skipped ? ("\nNo-URL skipped: " + skipped) : "") +
                "\n-> Confirm in Linkgrabber"
            );
        }
    }
}
