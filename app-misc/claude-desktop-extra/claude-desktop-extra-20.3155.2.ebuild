# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop linux-info optfeature xdg

DESCRIPTION="Claude AI Desktop with extra Linux features (unofficial repackage)"
HOMEPAGE="https://claude.ai https://github.com/patrickjaja/claude-desktop-extra"

MY_PV=$(ver_cut 1-3)
MY_PR=$(ver_cut 5)
MY_PN=claude-desktop

# Upstream renamed the project from claude-desktop-bin to claude-desktop-extra
# in v1.24012.9-8 (repository, packages and the ~/.config/Claude config file).
# The old GitHub repository is not a redirect -- it was recreated as a
# transitional mirror -- so releases are fetched from the new repository.
#
# Upstream repackages Anthropic's official Linux .deb: since v1.20186.1-2 the
# tarball ships the official usr/lib/claude-desktop tree verbatim (bundled
# Electron runtime included, patched app.asar at its stock resources/
# location, entrypoint already renamed to "claude"), so no separate Electron
# download is needed. Since v18.35363.2-4 the tarball filename carries the
# package release (-1 included), so each release tag has a unique distfile;
# earlier releases reused one filename and older ebuilds rename it to this
# same scheme. The first release of a version is tagged without the
# patch-level suffix (upstream package release 1), so a bare ${PV} maps to
# that tag and _pN to the v${MY_PV}-N re-releases.
#
# Anthropic renumbered the app itself with 2.110.0 (build of 2026-09-15),
# succeeding 1.52386.6: the old scheme's middle field was a build counter, so
# the smaller 110 is a rename rather than a downgrade. Portage orders every
# 2.x above every 1.x, so the bump needs no revision gymnastics. 2.2553.x,
# 2.7032.0, 2.9939.4, 2.26454.0, 2.31226.x, 2.37337.1 and 2.42304.0 are
# ordered above it the same way, field by field. 3.1623.0 (2026-10-21) was
# the next renumbering of the same kind, so 3.x sorts above every 2.x as is,
# and 4.29.0 (2026-10-28) is the one after that, sorting above every 3.x;
# 4.4212.0, 4.16336.0 and 4.23118.0 are ordered above it field by field.
# 5.1231.2 (2026-11-11) is the next renumbering, sorting above every 4.x;
# 5.11492.2 and 5.11492.5 are ordered above it field by field.
#
# 2.7032.0 is a large release: Electron 44.2.0 -> 44.4.3 and a Linux
# portability pass that takes upstream's patch set from 48 to 50. What
# reaches this ebuild is mostly a relaxation: busctl, secret-tool,
# kwallet-query and sqlite3 used to be spawned from a hardcoded /usr/bin
# path and now fall back to a PATH lookup when that file is absent
# (fix_host_tool_paths_linux, fix_detected_projects_linux), so none of them
# has to sit at a fixed location any more -- on Gentoo they already did.
# The launcher grew a --diagnose host-capability report, a RHEL qemu-kvm shim
# (inert here: it only appends a dir that this package does not install) and
# an XDG_SESSION_TYPE fix for TTY-started compositors.
#
# 2.9939.4 added a reader for ${XDG_CONFIG_HOME:-~/.config}/
# claude-desktop-flags.conf to the launcher (see pkg_postinst).
#
# 2.26454.0 (skipping 2.19675.1, whose changes it carries) stays on Electron
# 44.4.3 with the same four top-level members. Anthropic's native module
# (claude-native-binding.node) now links libpipewire-0.3.so.0 and the app's
# file containment does not start without it, hence the new pipewire
# RDEPEND; its glibc floor stays at 2.34. Recent Projects now reads the
# editors' state in-process, so the sqlite3 CLI is no longer spawned and
# its optfeature is gone. The tree gained resources/linux-mime/ (shared MIME
# types for .mcpb/.dxt extensions and .skill files, installed below) and
# 32 more UI locale JSONs; the rest of the 3884 -> 3925 entry count change
# is ion-dist chunks. The launcher changes only touch AppImage integration
# and the --diagnose report; the sed anchor below still matches once.
#
# 2.31226.0 (skipping 2.26454.2, a patch-set-unchanged rebuild) stays on
# Electron 44.4.3. Outside ion-dist the only new entry is resources/
# disclaimer, a small supervisor the app now starts stdio MCP servers,
# Claude Code sessions and the Android emulator through; it links only
# libc.so.6 (GLIBC_2.34 floor) via the standard /lib64 loader and is
# installed with the rest of the tree. The launcher diff is a comment.
#
# 2.31226.1_p2 packages upstream's -2, which adds an opt-in (off by default)
# "custom models" feature for the Code tab's model picker: third-party
# Anthropic-compatible endpoints configured under Settings -> Extra -> Models.
# Its Claude Code half is a Bun preload embedded in app.asar and written to
# the user's config dir at runtime, so it needs nothing from the system. The
# tree keeps its 3969 entries, layout and modes; outside app.asar and the
# ion-dist chunks only resources/chrome-native-host changed (same libc,
# libm and libgcc_s links, GLIBC_2.34 floor). The launcher is byte-identical
# to 2.31226.0's.
#
# 2.37337.1_p3 packages upstream's -3 (skipping 2.31226.1-3 to -5, whose
# patch-set changes it carries). Electron moves 44.4.3 -> 44.7.0 on the same
# Chromium 152.0.7977.130; the rebuilt binaries keep their NEEDED sets and
# glibc floors, and chrome-sandbox and chrome-native-host are unchanged.
# Outside the ion-dist chunks (3768 -> 3847) the tree keeps its entries,
# layout and modes, and the launcher is byte-identical to 2.31226.1_p2's.
# Upstream's new openssh optional dependency mirrors the official .deb and
# is already covered by the optfeature in pkg_postinst.
#
# 2.42304.0_p2 packages upstream's -2 (skipping 2.37337.1-4 and 2.42304.0-1,
# whose changes are CI and Nix-only). Electron moves 44.7.0 -> 44.7.2 and
# Chromium 152.0.7977.130 -> .149; the rebuilt binaries keep their NEEDED
# sets and glibc floors, and chrome-sandbox, chrome-native-host, disclaimer
# and the Computer Use bridges are unchanged. The only new entry outside the
# ion-dist chunks (3875 -> 4252) is resources/claude-ssh-askpass, Anthropic's
# static Go SSH_ASKPASS helper that relays ssh sign-in prompts to the app;
# it has no NEEDED entries and is installed with the rest of the tree. The
# -2 patch set adds a requestAnimationFrame fallback for popped-out session
# windows on native Wayland (CDB_POPOUT_RAF_SHIM=0 turns it off) and a
# DevTools switch under Settings -> Extra; neither needs anything from the
# system. The launcher, MIME package and copyright are byte-identical to
# 2.37337.1_p3's. The app.asar OVMF probe list still lacks Gentoo's
# OvmfX64 directory, so the launcher seed below stays.
#
# 3.6556.2_p5 packages upstream's -5 (skipping 2.42304.0-3 to -5,
# 2.42304.2, every 3.1623.x and 3.6556.2-1 to -4, whose changes it carries).
# Electron moves 44.7.2 -> 44.9.3 and Chromium 152.0.7977.149 -> .167; the
# Electron binary, the native modules and the Computer Use bridges keep
# their NEEDED sets and glibc floors, and chrome-sandbox, chrome-native-host
# and disclaimer are unchanged. Outside the ion-dist chunks (4252 -> 4486)
# the tree keeps its entries, layout and modes; MIME package and copyright
# are byte-identical. The patch set now points the in-app "Update available"
# check at upstream's GitHub releases instead of Anthropic's apt repository,
# keyed on a build-time stamp the distro packages write (see src_install).
# The launcher gained --reset-screen-sharing (forget the monitors shared
# with Computer Use on GNOME/KDE) and starts the app with a private
# fontconfig cache under ~/.cache/claude-desktop/fontconfig, derived from
# /etc/fonts/fonts.conf (CLAUDE_PRIVATE_FONT_CACHE=0 opts out); it only
# needs fontconfig and coreutils' timeout, both already present.
#
# 4.29.0 packages upstream's first release of it (skipping 3.6556.2-6 and -7,
# whose Computer Use and hung-window fixes it carries). Electron stays on
# 44.9.3; the Electron binary, the native modules, the Computer Use bridges
# and the other helpers keep their NEEDED sets and glibc floors, and the MIME
# package and copyright are byte-identical. Two layout changes: the locale
# JSONs and resources/claude-browser-shim.js moved from resources/ into
# app.asar, and the third-party setup window now ships as resources/
# ion-dist.asar; everything else, modes included, is as before, and the tree
# is still installed verbatim. The Cowork QEMU lookup changed: the app tries
# $CLAUDE_QEMU_PATH, then /usr/bin/qemu-system-<arch>, then PATH. Gentoo's
# qemu installs into /usr/bin, so nothing needs seeding. The launcher's only
# changes are that lookup in --diagnose and its comments; the sed anchor
# below still matches once.
#
# 4.29.0_p2 packages upstream's -2 (a day after the first release). Only
# the patched resources/app.asar differs from 4.29.0's tarball: the tree
# keeps its entries, layout, modes and binaries, and the launcher, MIME
# package and copyright are byte-identical. The patch set drops two
# features claude.ai made obsolete -- the Code transcript's stick-to-bottom
# fix (fix_epitaxy_autoscroll) and the "Calm the Cowork glow" switch in
# Settings -> Extra -- and neither needs anything from the system.
#
# 4.4212.0_p2 packages upstream's -2 (skipping 4.4212.0-1, whose changes it
# carries). Electron stays on 44.9.3. The tree keeps its entries, layout and
# modes, and the MIME package and copyright are byte-identical; besides the
# patched app.asar and ion-dist.asar, only the native binding,
# chrome-native-host and the Cowork smol-bin image changed, and the rebuilt
# binaries keep their NEEDED sets and glibc floors. The launcher now stops
# hung Computer Use bridge calls with "timeout -k 1" (TERM, then KILL)
# instead of "-s KILL", which coreutils' timeout supports; the sed anchor
# below still matches once. The -2 patch set makes the tray glyph follow
# the theme, with an "always white" switch under Settings -> Extra; neither
# needs anything from the system.
#
# 4.4212.0_p3 packages upstream's -3. Only the patched app.asar and the four
# Computer Use bridges differ from 4.4212.0_p2's tarball; the tree keeps its
# entries, layout and modes, the rebuilt bridges keep their NEEDED sets and
# glibc floors, and the launcher, MIME package and copyright are
# byte-identical. The -3 patch set adds an opt-in (off by default) switch
# under Settings -> Extra that lets Computer Use read and press app controls
# through the desktop accessibility bus (AT-SPI), via new ax-* bridge
# commands. It needs a running org.a11y.Bus, i.e. at-spi2-core's bus
# launcher, which Gentoo builds unconditionally; at-spi2-core is already
# required for the libatspi.so.0 and libatk-bridge-2.0.so.0 the Electron
# binary links, so nothing new is pulled in.
#
# 4.4212.0_p4 packages upstream's -4. Only the patched app.asar differs from
# 4.4212.0_p3's tarball: the tree keeps its entries, layout, modes and
# binaries, and the launcher, MIME package and copyright are byte-identical.
# The -4 patch set ends the GNOME and KDE Wayland Computer Use screen-sharing
# session within about 10 seconds of a cloud Cowork task ending; it needs
# nothing from the system.
#
# 4.16336.0 packages upstream's first release of it (skipping 4.4212.0-5,
# whose changes it carries). Electron stays on 44.9.3 and the Electron
# binary is unchanged; the rebuilt native binding, Computer Use bridges,
# claude-ssh-askpass and cowork-linux-helper keep their NEEDED sets and
# glibc floors, and the MIME package, icons and copyright are
# byte-identical. Upstream dropped the unused macOS TrayIconTemplate*.png
# from resources/ and added resources/ion-dist/index.html, a static page
# for older versions still running after an upgrade; the tree is still
# installed verbatim. New in 4.4212.0-5 is resources/linux-udev/: an opt-in
# udev rule giving the active seat user a uaccess ACL on /dev/tpmrm0 (cloud
# Cowork and Dispatch only reach this computer's Computer Use with a
# TPM-backed device key), the root helper cdb-tpm-access that links that
# rule into /etc/udev/rules.d and back out, and a polkit action for running
# the helper via pkexec from Settings -> Extra -> Computer Use. The helper
# only accepts the rule at /usr/lib/claude-desktop/resources/linux-udev/,
# which is where this ebuild installs it; the rule stays disabled until the
# user enables it, and the polkit action is installed below like upstream's
# own packages do. The launcher's only changes are the matching device-key
# checks in --diagnose; the sed anchor below still matches once.
#
# 4.16336.0_p4 packages upstream's -4 (skipping -2 and -3, whose changes it
# carries). Only the patched resources/app.asar differs from 4.16336.0's
# tarball: the tree keeps its entries, layout, modes and binaries, and the
# launcher, MIME package and copyright are byte-identical. The -2 to -4
# patch sets add opt-in (off by default) Community switches under Settings
# -> Extra: Auto-fix notices when a PR is ready to merge or gets comments
# after merging, trusted Auto-fix PR authors, a delay before auto-archiving
# a merged or closed PR's session, and a native "Allow always" dialog for
# starting other Code sessions. All of them run inside the app and need
# nothing from the system.
#
# 4.23118.0_p5 packages upstream's -5 (skipping 4.23118.0-1 to -4, whose
# changes it carries). Electron stays on 44.9.3 and is byte-identical to
# 4.16336.0_p4's, as are the native binding, the Computer Use bridges,
# chrome-sandbox, chrome-native-host, disclaimer and cowork-linux-helper.
# Only the patched app.asar and ion-dist.asar, the Cowork smol-bin image
# and the rebuilt static claude-ssh-askpass (still no NEEDED entries)
# differ: the tree keeps its entries, layout and modes, and the launcher,
# linux-udev files, MIME package and copyright are byte-identical. The
# patch sets regroup the Community switches under Settings -> Extra, fix
# the Models page in 3P deployments and extend the opt-in auto-archive
# delay and session-start dialog; none of it needs anything from the
# system. The app.asar OVMF probe list still lacks Gentoo's OvmfX64
# directory, so the launcher seed below stays. (The KVM access helper in
# upstream's changelog of the same day is not in this release.)
#
# 4.23118.0_p6 packages upstream's -6. Electron, the native modules, the
# Computer Use bridges and every other binary are byte-identical to
# 4.23118.0_p5's, and so are the MIME package, icons and copyright; besides
# the patched app.asar and ion-dist.asar only resources/linux-udev/ changed.
# It gains the opt-in KVM access for the local Cowork VM: a udev rule giving
# the active seat user a uaccess ACL on /dev/kvm and /dev/vhost-vsock, a
# modules-load.d file loading vhost_vsock at boot (OpenRC's modules-load
# service reads that directory too), the root helper cdb-kvm-access linking
# both into /etc and back out, and its polkit action, installed below like
# the TPM one. Like cdb-tpm-access it only accepts its files at
# /usr/lib/claude-desktop/resources/linux-udev/ and needs udevadm and, for
# "enable", modprobe; both helpers' "disable" now also clears the node's
# extended ACL with setfacl (sys-apps/acl, see pkg_postinst). The launcher
# only renames its --diagnose sections and hints; the sed anchor below still
# matches once.
#
# 4.23118.1_p4 packages upstream's -4 (skipping 4.23118.1-1 to -3, whose
# changes it carries). Upstream 4.23118.1 is a point fix of 4.23118.0;
# Electron, the native modules, the Computer Use bridges and every other
# binary are byte-identical to 4.23118.0_p6's, and so are linux-udev/, the
# MIME package, icons and copyright. Only the patched app.asar and
# ion-dist.asar, the Cowork smol-bin image and the launcher differ; the tree
# keeps its entries, layout and modes. Since 4.23118 the app narrows its
# own PATH to system folders, and the patch set now runs host tools by
# absolute path from those (/usr/bin, /bin, /usr/sbin, /sbin) plus the
# root-owned read-only dirs of the starting PATH, ignoring user-writable
# copies; every tool this ebuild depends on or suggests is installed there.
# Named profiles get their own window identity (com.anthropic.Claude-<name>)
# when the launcher-written per-profile .desktop exists; the default
# profile, and so the .desktop installed below, is unchanged. The launcher
# writes StartupWMClass into those profile files, splits path lists without
# glob expansion and reports tool folders in --diagnose; the sed anchor
# below still matches once, and the app.asar OVMF probe list still lacks
# Gentoo's OvmfX64 directory, so the seed stays.
#
# 5.1231.2_p2 packages upstream's -2 (skipping 5.1231.2-1, whose changes it
# carries). Electron moves from 44.9.3 to 45.2.1; the claude binary keeps
# its NEEDED set and GLIBC_2.25 floor, and chrome_crashpad_handler drops
# libglib-2.0. The native binding is now shipped 0755 (it was 0644), and
# the only new entry is resources/app.asar.unpacked/resources/github-mcp/
# github-mcp-server, the GitHub connector binary Anthropic now starts from
# there: a statically linked Go executable with no NEEDED entries, installed
# with its mode by the cp -a below and covered by QA_PREBUILT. The x11,
# wlroots and kwin Computer Use bridges were rebuilt with unchanged links
# (kwin-portal-bridge keeps its GLIBC_2.39 floor, the others stay static);
# gnome-portal-bridge, linux-udev/, the MIME package, icons and copyright
# are byte-identical. The launcher only grows
# --diagnose (screenshot filter, the opt-in Escape stop key, no KWallet
# start outside KDE) and drops the Claude keyword, which repeats Name=, from
# the profile .desktop files it writes -- desktop-file-utils 0.29 flags it.
# The -r2 desktop entry installed below follows suit. The sed anchor below
# still matches once, and the app.asar OVMF probe list still lacks Gentoo's
# OvmfX64 directory, so the seed stays. Upstream's new Chrome Web Store
# extensions for the built-in browser (behind server flags) read native
# messaging hosts from /etc/claude-desktop/native-messaging-hosts; nothing
# is installed there.
#
# 5.1231.2_p3 packages upstream's -3, which only changes app.asar and the
# bundled wlroots-bridge (rebuilt, still static-pie): sway, Hyprland and
# niri now get the Computer Use glow and Anthropic's drawn cursor through
# the bridge's own click-through overlay, so nothing new is needed at
# runtime. File list, modes, the NEEDED sets and glibc floors, launcher,
# MIME package, icons and copyright are identical to -2, so the sed anchor
# below still matches once; the app.asar OVMF probe list still lacks
# Gentoo's OvmfX64 directory, so the seed stays.
#
# 5.11492.2_p2 packages upstream's -2 (skipping 5.11492.2-1, whose changes
# it carries); Electron stays at 45.2.1.
# File list and modes, the NEEDED sets and glibc floors, the MIME package,
# icons and copyright are identical to 5.1231.2-3. The rebuilt
# kwin-portal-bridge and gnome-portal-bridge now draw the Computer Use glow
# themselves (gnome-portal-bridge through click-through XWayland windows,
# which a GNOME Wayland session provides) with unchanged links. The
# launcher only adds Secret Service provider and keyring-lock lines to
# --diagnose through the busctl, dbus-send or gdbus it already probed; the
# sed anchor below still matches once, and the app.asar OVMF probe list
# still lacks Gentoo's OvmfX64 directory, so the seed stays. The new opt-in
# Jira issue tracker talks only to the user's Jira Cloud site over HTTPS
# and stores its token through the existing keyring path.
#
# 5.11492.5 packages upstream's first release of it; Electron stays at
# 45.2.1. Only the patched app.asar and ion-dist.asar and the Cowork
# smol-bin image differ from 5.11492.2-2: file list and modes, every ELF
# binary (so the NEEDED sets and glibc floors), the launcher, the MIME
# package, icons and copyright are byte-identical, so the sed anchor below
# still matches once. The app.asar OVMF probe list still lacks Gentoo's
# OvmfX64 directory, so the seed stays. The patch set only syncs the
# Deployment key list and the GrowthBook flag catalogue with upstream.
#
# 5.11492.5_p2 packages upstream's -2 re-release. Only the patched app.asar
# differs from -1 (custom themes gain animated SVG backdrops, frosted glass
# and new scene themes): file list and modes, every ELF binary, the
# launcher, the MIME package, icons and copyright are byte-identical, so the
# sed anchor below still matches once and the OVMF seed stays.
#
# 5.11492.5_p6 packages upstream's -6 (skipping -3 to -5, whose changes it
# carries). Only the patched app.asar and the launcher differ from -2: file
# list and modes, every ELF binary (so the NEEDED sets and glibc floors),
# the MIME package, icons and copyright are byte-identical. The launcher
# only explains the row_pk_no_row and row_pk_directory keyless device-key
# reasons in --diagnose; the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks Gentoo's OvmfX64 directory, so the
# seed stays. The patch sets add opt-in GitHub alert callouts, frosted Chat
# composer switches, transparent-window fixes and adaptive thinking for
# custom models; all of it runs inside the app.
#
# 5.11492.5_p9 packages upstream's -9 (skipping -7 and -8, whose changes it
# carries). Only the patched app.asar differs from -6: file list and modes,
# every ELF binary (so the NEEDED sets and glibc floors), the launcher, the
# MIME package, icons and copyright are byte-identical, so the sed anchor
# below still matches once, and the app.asar OVMF probe list still lacks
# Gentoo's OvmfX64 directory, so the seed stays. The patch sets add Linux
# distribution themes, a per-conversation session header and OpenCode
# presets for custom models; all of it runs inside the app.
#
# 5.11492.5_p11 packages upstream's -11 (skipping -10, whose changes it
# carries). Only the patched app.asar and the launcher differ from -9: file
# list and modes, every ELF binary (so the NEEDED sets and glibc floors),
# the MIME package, icons and copyright are byte-identical. The launcher
# gains --trigger-shortcut ACTION, which hands an opt-in Custom Shortcuts
# action (voice mode, new voice chat, read aloud) to the running app over
# its Quick Entry socket through socat (already required) or python3, for
# compositors without the GlobalShortcuts portal; --reload-theme now shares
# that code. The sed anchor below still matches once, and the app.asar OVMF
# probe list still lacks Gentoo's OvmfX64 directory, so the seed stays. The
# patch sets also clear the transparent window's input backing; all of it
# runs inside the app.
#
# 5.11492.5_p12 packages upstream's -12. Only the patched app.asar differs
# from -11: file list and modes, every ELF binary (so the NEEDED sets and
# glibc floors), the launcher, the MIME package, icons and copyright are
# byte-identical, so the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks Gentoo's OvmfX64 directory, so the
# seed stays. The patch set only clears more transparent-window backings
# and fades the Code transcript at the input; all of it runs inside the app.
#
# 6.28899.2_p2 packages upstream's -2 (skipping 6.28899.2-1, whose changes
# it carries), the first of upstream's 6.x line; Electron moves from 45.2.1
# to 45.3.3. File list and modes, the NEEDED sets and glibc floors of every
# ELF binary, the launcher, the MIME package, icons and copyright are
# identical to 5.11492.5-12, so the sed anchor below still matches once, and
# the app.asar OVMF probe list still lacks Gentoo's OvmfX64 directory, so
# the seed stays. Upstream's new launcher.js and earlyShell.js entry points
# live inside app.asar; the early shell opts out whenever arguments are
# passed, which the launcher always does. The patch sets re-fit the patches
# to the re-minified bundle and explain in Settings why Computer Use is off;
# all of it runs inside the app.
#
# 6.28899.6_p2 packages upstream's -2 (skipping 6.28899.6-1, whose changes
# it carries); Electron stays at 45.3.3. File list and modes, the NEEDED sets
# and glibc floors of every ELF binary, the launcher, the MIME package, udev
# rules, icons and copyright are identical to 6.28899.2-2, so the sed anchor
# below still matches once, and the app.asar OVMF probe list still lacks
# Gentoo's OvmfX64 directory, so the seed stays. The patch set only makes
# more surfaces see-through under Transparent window, inside the app.
#
# 6.28899.6_p3 packages upstream's -3. Only the patched app.asar and the
# launcher differ from -2: file list and modes, every ELF binary (so the
# NEEDED sets and glibc floors), the MIME package, udev rules, icons and
# copyright are byte-identical. The launcher only accepts the new send-now
# action for --trigger-shortcut, so the sed anchor below still matches once,
# and the app.asar OVMF probe list still lacks Gentoo's OvmfX64 directory,
# so the seed stays. The patch set adds a Send queued message now shortcut,
# Read aloud in Code-tab sessions, Extra items in Settings search and a
# redrawn theme; all of it runs inside the app.
#
# 6.28899.6_p4 packages upstream's -4. Only the patched app.asar differs
# from -3: launcher, file list and modes, every ELF binary (NEEDED sets and
# glibc floors), the MIME package, udev rules, icons and copyright are
# byte-identical, and the OVMF probe list still lacks OvmfX64. New is the
# "Install as app" artifact feature: it writes per-user .desktop entries and
# hicolor icons under $XDG_DATA_HOME whose Exec= is /usr/bin/claude-desktop
# (installed by dobin below) and whose fallback Icon= is claude-desktop (the
# hicolor tree installed below). It then runs update-desktop-database and
# gtk-update-icon-cache on those user dirs best-effort, ignoring failures,
# so neither tool is a dependency. The Jira sidebar changes are in-app only.
#
# 18.19841.1_p2 packages upstream's -2 (skipping 18.19841.1-1, whose changes
# it carries). Anthropic jumped from 6.x to 18.x; Portage orders it above
# every 6.x field by field. Electron moves from 45.3.3 to 45.4.1; the rebuilt
# Electron binary, native binding, disclaimer and cowork-linux-helper keep
# their NEEDED sets and glibc floors, and the launcher, MIME package, udev
# rules, icons and copyright are byte-identical, so the sed anchor below
# still matches once; the app.asar OVMF probe list still lacks OvmfX64, so
# the seed stays. The only new entries are four plain-text placeholders in
# resources/hidden-gpu-drivers/, named after GPU driver libraries, that keep
# those drivers from loading while hardware acceleration is off; they are
# not ELF files and are installed with the rest of the tree. Upstream now
# ships "Install as app" itself and names the entries it writes
# com.anthropic.Claude.ArtifactApp_<id>.desktop instead of the patch set's
# artifact-<id>.desktop (see pkg_postinst); their Exec= is still the
# launcher, /usr/bin/claude-desktop. KWallet cookie decryption moved into
# the native binding, which asks kwalletd over D-Bus instead of spawning
# kwallet-query; both come from kde-frameworks/kwallet-runtime, so the
# optfeature stays.
#
# 18.19841.1_p4 packages upstream's -4 (skipping -3, whose changes it
# carries). Only the patched app.asar differs from -2: file list and modes,
# every ELF binary (so the NEEDED sets and glibc floors), ion-dist.asar, the
# launcher, the MIME package, udev rules, icons and copyright are
# byte-identical, so the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks OvmfX64, so the seed stays. The patch
# sets switch the opt-in Panel tabs to upstream's own tabbed side panel and
# let custom themes and Transparent window clear more chat surfaces; all of
# it runs inside the app.
#
# 18.35363.2 packages upstream's first release of it; Electron moves from
# 45.4.1 to 45.6.1. File list and modes are identical to 18.19841.1-4, and
# the rebuilt Electron binary, crashpad handler, bundled libraries, native
# binding, chrome-native-host and cowork-linux-helper keep their NEEDED sets
# and glibc floors. The launcher, MIME package, udev rules, icons and
# copyright are byte-identical, so the sed anchor below still matches once,
# and the app.asar OVMF probe list still lacks OvmfX64, so the seed stays.
# Upstream now ships the Linux /etc/claude-desktop/org-plugins path the patch
# set used to add; nothing is installed there. The patch set otherwise only
# re-fits its patches to the new bundle; all of it runs inside the app.
#
# 18.35363.2_p2 packages upstream's -2. Only the patched app.asar differs
# from -1: file list and modes, every ELF binary (so the NEEDED sets and
# glibc floors), ion-dist.asar, the launcher, the MIME package, udev rules,
# icons and copyright are byte-identical, so the sed anchor below still
# matches once, and the app.asar OVMF probe list still lacks OvmfX64, so the
# seed stays. The patch set adds a Claude Desktop Extra card to Help ->
# About (fed by the release stamp written below) and three community
# themes; all of it runs inside the app.
#
# 18.35363.2_p6 packages upstream's -6 (skipping -3 to -5, whose changes it
# carries). Upstream now names the release tarball
# ${MY_PN}-${MY_PV}-<pkgrel>-linux.tar.gz, which is the name the distfile
# was already renamed to, so SRC_URI fetches it as is. Only the patched
# app.asar differs from -2: file list and modes, every ELF binary (so the
# NEEDED sets and glibc floors), ion-dist.asar, the launcher, the MIME
# package, udev rules, icons and copyright are byte-identical, so the sed
# anchor below still matches once, and the app.asar OVMF probe list still
# lacks OvmfX64, so the seed stays. The patch set labels the tray of named
# profiles, drops the Help -> Claude Desktop Extra menu item again (the
# About card stays) and adds opt-in Code session instructions; all of it
# runs inside the app.
#
# 18.57950.2 packages upstream's first release of it; Electron stays at
# 45.6.1. File list and modes are identical to 18.35363.2-6, and the rebuilt
# Electron binary, native binding, node-pty, chrome-native-host and the
# static cowork-linux-helper keep their NEEDED sets and glibc floors. The
# launcher, MIME package, udev rules, icons and copyright are byte-identical,
# so the sed anchor below still matches once, and the app.asar OVMF probe
# list still lacks OvmfX64, so the seed stays. The patch set adds an opt-in
# Sessions row to the sidebar and a configurable Code session instructions
# limit, and re-fits its patches to the new bundle; all of it runs inside
# the app.
#
# 19.9903.1 packages upstream's first release of it (skipping 19.9903.0,
# whose changes it carries). Anthropic's 19.x sorts above every 18.x field
# by field. Electron moves from 45.6.1 to 45.7.0. File list and modes are
# identical to 18.57950.2, and the rebuilt binaries keep their NEEDED sets
# and glibc floors, except that the native binding and chrome-native-host
# no longer link libgcc_s.so.1, which the Electron binary still needs. The
# launcher, MIME package, udev rules, icons and copyright are
# byte-identical, so the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks OvmfX64, so the seed stays. The
# patch sets re-fit the patches to the new bundle, mark app text read
# through the opt-in accessibility tools as data, withhold more secret
# fields, accept more key names on the ydotool route and redraw the
# Computer Use glow; all of it runs inside the app.
#
# 19.9903.1_p3 packages upstream's third release of it (-2 included);
# Electron stays at 45.7.0. File list and modes are identical to
# 19.9903.1-1; only app.asar and the four Computer Use bridges are rebuilt,
# and the bridges keep their NEEDED sets and glibc floors. The launcher,
# MIME package, udev rules, icons and copyright are byte-identical, so the
# sed anchor below still matches once, and the app.asar OVMF probe list
# still lacks OvmfX64, so the seed stays. The patch set moves custom-model
# routing into an in-app forwarder on a per-user Unix socket (no network
# port, no new host tool), adds an Ollama preset and keyless providers, and
# updates the Computer Use glow, cursor and accessibility quoting; all of
# it runs inside the app.
#
# 19.9903.1_p4 packages upstream's fourth release of it; Electron stays at
# 45.7.0. File list and modes are identical to 19.9903.1-3 and only
# app.asar is rebuilt, so every ELF binary keeps its NEEDED set and glibc
# floor. The launcher, MIME package, udev rules, icons and copyright are
# byte-identical, so the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks OvmfX64, so the seed stays. The
# patch set adds an Ollama context check to the Models and Deployment
# pages (an in-app probe of a loopback gateway's /api/version and /api/ps)
# and recognises third-party mode in named profiles; all of it runs inside
# the app.
#
# 19.9903.1_p5 packages upstream's fifth release of it; Electron stays at
# 45.7.0. File list and modes are identical to 19.9903.1-4 and only
# app.asar is rebuilt, so every ELF binary keeps its NEEDED set and glibc
# floor. The launcher, MIME package, udev rules, icons and copyright are
# byte-identical, so the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks OvmfX64, so the seed stays. The
# patch set lets Remote Control and custom models coexist (one side per
# Code session, plus an opt-in "Prefer Remote Control in new sessions"
# switch); all of it runs inside the app.
#
# 19.28495.1_p3 packages upstream's -3 (skipping -1 and -2; -2's tarball is
# byte-identical to -3's). Electron stays at 45.7.0. File list and modes are
# identical to 19.9903.1-5; the rebuilt Electron binary, native binding,
# github-mcp-server, disclaimer and cowork-linux-helper keep their NEEDED
# sets and glibc floors. The launcher, MIME package, udev rules, icons and
# copyright are byte-identical, so the sed anchor below still matches once,
# and the app.asar OVMF probe list still lacks OvmfX64, so the seed stays.
# The patch sets re-fit the patches to the new bundle, drop
# fix_focus_follows_mouse_raise (absorbed upstream), give the new second
# Claude window the configured title bar mode and let a top-level customCss
# apply without an active theme; all of it runs inside the app.
#
# 19.28495.1_p5 packages upstream's -5 (skipping -4). Only app.asar is
# rebuilt; file list, modes, ELF NEEDED sets, glibc floors, launcher, MIME
# package, udev rules, icons and copyright are byte-identical to -3, so the
# sed anchor below still matches once, and the app.asar OVMF probe list
# still lacks OvmfX64, so the seed stays. The patch set fixes the Extra
# settings pages inside the new grid Settings dialog, loads the Jira page and
# theme picker in their own in-memory session (upstream's uiSchemesLatched
# filter blocked file:// pages) and adds an opt-in System section in the
# Code side panel that reads /proc and /sys; all of it runs inside the app.
#
# 19.39161.1 packages upstream's first release of Anthropic's 19.39161.1.
# Electron stays at 45.7.0. File list and modes are identical to
# 19.28495.1-5; the rebuilt Electron binary, native binding, chrome-native-
# host, claude-ssh-askpass and cowork-linux-helper keep their NEEDED sets and
# glibc floors. The launcher, MIME package, udev rules, icons and copyright
# are byte-identical, so the sed anchor below still matches once, and the
# app.asar OVMF probe list still lacks OvmfX64, so the seed stays. The patch
# set re-fits Computer Use and custom models to the new bundle and follows
# upstream's move of its bundled pages to claude-ui://bundle; all of it runs
# inside the app.
#
# 19.39161.4 packages upstream's first release of Anthropic's 19.39161.4,
# with the patch set unchanged from 19.39161.1. Electron stays at 45.7.0.
# Only the Electron binary, app.asar, ion-dist.asar, the native binding and
# smol-bin.x64.img are rebuilt; file list, modes, ELF NEEDED sets, glibc
# floors, launcher, MIME package, udev rules, icons and copyright are
# identical to 19.39161.1, so the sed anchor below still matches once, and
# the app.asar OVMF probe list still lacks OvmfX64, so the seed stays.
#
# 19.39161.7 packages upstream's first release of Anthropic's 19.39161.7
# (skipping 19.39161.4-2, whose tarball is byte-identical to -1; only
# upstream's Nix package changed), with the patch set unchanged from
# 19.39161.4. Only app.asar, ion-dist.asar and smol-bin.x64.img are rebuilt;
# the Electron binary (45.7.0) and every other ELF file, the file list and
# modes, launcher, MIME package, udev rules, icons and copyright are
# byte-identical to 19.39161.4, so the sed anchor below still matches once,
# and the app.asar OVMF probe list still lacks OvmfX64, so the seed stays.
#
# 19.39161.7_p3 packages upstream's -3 (skipping -2, whose tarball differs
# from -3 only in app.asar). Electron stays at 45.7.0. File list and modes
# are identical to -1; only app.asar, the launcher and the statically linked
# wlroots-bridge and x11-bridge plus kwin-portal-bridge are rebuilt, and
# kwin-portal-bridge keeps its NEEDED set and GLIBC_2.39 floor. MIME
# package, udev rules, icons and copyright are byte-identical. The launcher
# only gains a Quick write section in --diagnose (bash coproc and coreutils'
# timeout), so the sed anchor below still matches once, and the app.asar
# OVMF probe list still lacks OvmfX64, so the seed stays. The patch sets
# bring Anthropic's Quick write (dictation) to Wayland on sway, Hyprland and
# KDE Plasma 6.6+ through the bundled bridges -- no new host tool; on KDE
# the bridge drives XWayland, which Plasma Wayland sessions already have --
# and fix the transparent window's headers and Duet panes; all of it runs
# inside the app.
#
# 19.56994.1_p2 packages upstream's -2 of Anthropic's 19.56994.1 (skipping
# 19.39161.7-4, -5 and 19.56994.1-1, whose changes it carries). Electron
# moves 45.7.0 -> 45.8.2. File list and modes are identical to
# 19.39161.7-3; the rebuilt Electron binary and libraries, native binding,
# cowork-linux-helper and the Computer Use bridges keep their NEEDED sets and
# glibc floors. MIME package, udev rules, icons and copyright are
# byte-identical. The launcher only changes --diagnose text, recognises
# Umbriel's UMBRIEL_SOCKET for wlroots-bridge and accepts two more
# --trigger-shortcut actions, so the sed anchor below still matches once,
# and the app.asar OVMF probe list still lacks OvmfX64, so the seed stays.
# On GNOME (and KDE Plasma below 6.6) Quick write is now left to
# Anthropic's own Wayland version, which installs its GNOME Shell extension
# into the user's ~/.local/share/gnome-shell/extensions at runtime, so
# nothing is installed system-wide for it; the rest of the patch sets
# re-fit the patches to the new bundle and run inside the app.
#
# 19.56994.1_p4 packages upstream's -4 (skipping -3, whose changes it
# carries). Electron stays at 45.8.2. The file list and modes only gain a
# top-level com.anthropic.Claude.desktop, which -3 added for the AUR
# PKGBUILD; it is byte-identical to the entry in FILESDIR, which stays.
# Only app.asar, the launcher and the four Computer Use bridges are
# rebuilt, and they keep their NEEDED sets and glibc floors. MIME package,
# udev rules, icons and copyright are byte-identical. The launcher only
# changes --diagnose and Quick write routing (python3 was already used
# there), so the sed anchor below still matches once, and the app.asar
# OVMF probe list still lacks OvmfX64, so the seed stays. The opt-in
# wlroots-bridge for other wlroots-protocol compositors (labwc, ...) and
# this package's Quick write on GNOME 48+, Umbriel and Wayfire run through
# the bundled bridges and need no new host tool.
#
# 20.3155.1_p2 packages upstream's -2 of Anthropic's 20.3155.1 (skipping
# 19.56994.1-5, -6 and 20.3155.1-1, whose changes it carries); 20.x sorts
# above every 19.x field by field. The Electron binary (45.8.2), the
# Computer Use bridges and the launcher are byte-identical to 19.56994.1-4's,
# as are the MIME package, udev rules, icons and copyright, so the sed
# anchor below still matches once; the app.asar OVMF probe list still lacks
# OvmfX64, so the seed stays. Besides app.asar, ion-dist.asar and the
# Cowork smol-bin image, only the native binding and the static
# cowork-linux-helper are rebuilt, with unchanged NEEDED sets and glibc
# floors; the only entry gone is resources/ion-dist/index.html. New from
# Anthropic, Quick write mutes other sound while dictating (on by default):
# the native binding dlopens libpulse.so.0 for it and talks to a PulseAudio
# server (pipewire[sound-server] or pulseaudio-daemon); without the library
# the muting silently does nothing, hence an optfeature rather than an
# RDEPEND. The patch sets drop the Diff view modes and Panel tabs switches
# for Anthropic's own, keep a maximized, fullscreen or tiled main window at
# the size the desktop gives it at start, add an opt-in wlroots-bridge for
# other wlroots-protocol compositors and this package's Quick write on GNOME
# 48+, Umbriel and Wayfire with configurable keys; all of it runs inside the
# app or through the bundled bridges.
#
# 20.3155.1_p5 packages upstream's -5 (skipping -3 and -4, whose changes it
# carries). Only the patched app.asar and the rebuilt kwin-portal-bridge
# differ from -2; the bridge keeps its NEEDED set and GLIBC_2.39 floor. File
# list and modes, every other ELF binary, the launcher, the MIME package,
# udev rules, icons and copyright are byte-identical, so the sed anchor below
# still matches once, and the app.asar OVMF probe list still lacks OvmfX64,
# so the seed stays. The patch sets draw the dictation waveform from the
# first frame on native Wayland, bring custom themes back to pop-out windows,
# leave an unreadable theme config untouched and accept key combinations as
# Quick write hold keys on KDE Plasma through the bundled bridge; all of it
# runs inside the app or through the bundled bridges.
#
# 20.3155.2 packages upstream's first release of Anthropic's 20.3155.2
# (skipping 20.3155.1-6, whose changes it carries). Electron (45.8.2), the
# Computer Use bridges, the static cowork-linux-helper and the launcher are
# byte-identical to 20.3155.1-5's, as are the file list and modes, the MIME
# package, udev rules, icons and copyright, so the sed anchor below still
# matches once; the app.asar OVMF probe list still lacks OvmfX64, so the
# seed stays. Besides app.asar, ion-dist.asar and the Cowork smol-bin image,
# only the native binding is rebuilt, with an unchanged NEEDED set,
# GLIBC_2.34 floor and libpulse dlopen. The patch sets fix the Neon Rain
# backdrop loop and refuse reserved Quick write combinations on every path
# on KDE Plasma; all of it runs inside the app or through the bundled
# bridges.
MY_TAG="v${MY_PV}${MY_PR:+-${MY_PR}}"
SRC_URI="https://github.com/patrickjaja/claude-desktop-extra/releases/download/${MY_TAG}/${MY_PN}-${MY_PV}-${MY_PR:-1}-linux.tar.gz"

S="${WORKDIR}"

LICENSE="Anthropic-TOS"
SLOT="0"
KEYWORDS="~amd64"

IUSE="cowork wayland"

RESTRICT="bindist mirror strip"
QA_PREBUILT="usr/lib/${MY_PN}/*"

# Since v1.18286.0-3 upstream bundles static first-party Computer Use bridges
# (x11-bridge, wlroots-bridge, gnome-portal-bridge, kwin-portal-bridge) --
# under resources/ as of v1.20186.1-2 -- replacing the former third-party
# tool cascades:
#  - X11/XWayland: x11-bridge replaces xdotool, scrot, wmctrl and imagemagick's
#    import (no third-party fallback remains, so the X flag deps are gone)
#  - Sway/Hyprland/Niri: wlroots-bridge replaces ydotool and grim
#  - GNOME Wayland: gnome-portal-bridge (needs PipeWire >= 1.0.5, which GNOME
#    setups already run) replaces ydotool and the gnome-screenshot cascade
# Residual soft deps: ydotool for exotic Wayland compositors only, and
# imagemagick's convert alongside spectacle (shipped with KDE, not depended on
# here) for KDE Wayland below Plasma 6.6. Since v2.7032.0 a bridge is only
# selected after it answers a `--version` run, so a bridge that cannot start
# falls through to the next tier instead of failing the capture. Since
# v2.19675.1 the official build carries its own Computer Use for a subset of
# accounts and desktops; upstream's bridges stay enabled and take precedence.
# xdg-open backs every link and "Open in ..." target, and is also the
# fallback opener in claude-browser-shim.js, the $BROWSER shim v2.7032.0 added
# for links opened from a Code session (inside app.asar since v4.29.0).
# socat is the faster --toggle socket client and, since v2.26454.0, also
# half of the Claude Code shell sandbox (with bubblewrap, see pkg_postinst).
# No dev-util/claude-code dependency: the app downloads and checksum-verifies
# its own Claude Code CLI matching the version it requires; a system claude
# binary is only used via the opt-in CLAUDE_CODE_LOCAL_BINARY=/path/to/claude.
# The tty-detach added in v1.24012.9-14 needs ps (sys-process/procps) and
# setsid (sys-apps/util-linux); both are @system, and the launcher only warns
# when setsid is missing, so neither is listed here. Two more tools from
# v2.7032.0's --diagnose capability table are left out for the same kind of
# reason: python3 (it drives --install-gnome-hotkey, --1p/--3p and the jsonc
# feature-flag overrides) is @system via dev-lang/python, and systemd-inhibit
# -- the logind idle inhibitor "Keep computer awake" needs on desktops with no
# GNOME or freedesktop power service, i.e. sway, Hyprland, niri, i3 -- ships
# only with sys-apps/systemd, elogind's equivalent going by another name, so
# there is nothing portable to depend on.
RDEPEND="
	cowork? (
		app-emulation/qemu[qemu_softmmu_targets_x86_64]
		app-emulation/virtiofsd
	)
	wayland? (
		media-gfx/imagemagick
		x11-misc/ydotool
	)
	media-video/pipewire
	net-libs/nodejs
	net-misc/socat
	x11-misc/xdg-utils
"

pkg_setup() {
	# The local Cowork VM needs /dev/kvm and /dev/vhost-vsock; since
	# v4.23118.0-6 the app's "Enable KVM access" also loads vhost_vsock.
	if use cowork; then
		CONFIG_CHECK="~KVM ~VHOST_VSOCK"
		local WARNING_VHOST_VSOCK="needed for /dev/vhost-vsock (local Cowork)"
		linux-info_pkg_setup
	fi
}

src_prepare() {
	default

	# Both upstream's launcher diagnostics and its patched firmware probe
	# list in app.asar honor CLAUDE_OVMF_CODE_PATH as the first OVMF
	# candidate, but the built-in list only covers the Debian, Fedora and
	# Arch locations. Gentoo ships the firmware via sys-firmware/edk2-bin
	# (pulled in by qemu) under /usr/share/edk2/OvmfX64/, so seed the
	# documented override in the launcher instead of installing compat
	# symlinks under /usr/share/OVMF/. The variable-store template is
	# derived from the CODE path by replacing OVMF_CODE with OVMF_VARS,
	# which resolves within the same directory. virtiofsd needs no
	# override: Gentoo's /usr/libexec/virtiofsd is already probed.
	[[ $(grep -c '^set -euo pipefail$' launcher/claude-desktop) -eq 1 ]] \
		|| die "launcher injection anchor not found exactly once"
	sed -i '/^set -euo pipefail$/a\
\
# Gentoo: default the Cowork firmware probe to the sys-firmware/edk2-bin\
# OVMF location, which the built-in probe list does not cover.\
: "${CLAUDE_OVMF_CODE_PATH:=/usr/share/edk2/OvmfX64/OVMF_CODE.fd}"\
export CLAUDE_OVMF_CODE_PATH' launcher/claude-desktop \
		|| die "failed to patch launcher"
}

src_install() {
	local destdir="/usr/lib/${MY_PN}"

	# Install the application tree verbatim: it matches the official .deb's
	# usr/lib/claude-desktop byte-identical except for the patched
	# resources/app.asar, the CU bridge binaries added to resources/, and
	# the Electron entrypoint shipped pre-renamed to "claude" -- which is
	# where the launcher resolves it (APP_ID="claude"). Electron auto-loads
	# the exe-adjacent resources/app.asar, so nothing is passed on the
	# command line. Since v1.21459.0 upstream dropped its desktopName pin,
	# so the window WM_CLASS / Wayland app_id is the official build's
	# "com.anthropic.Claude" -- the installed .desktop file is named after
	# it and sets it as StartupWMClass (reverse-DNS id, required for
	# xdg-desktop-portal to resolve the app for persistent portal grants).
	# cp -a preserves the executable bits that doins would strip, which the
	# bridges, helpers and chrome-sandbox rely on.
	dodir "${destdir}"
	cp -a "${S}/${MY_PN}/." "${ED}${destdir}/" || die "failed to install app tree"

	# chrome-sandbox must be SUID root for Chromium's setuid sandbox. This
	# only started mattering outside X11 in v1.49585.0-5: the launcher used
	# to append --no-sandbox to every Wayland and XWayland launch, so those
	# sessions ran remote claude.ai content unsandboxed no matter what mode
	# the binary carried. The switch is now withheld everywhere except the
	# AppImage (a FUSE mount cannot carry a SUID bit), which we do not ship,
	# and the CLAUDE_DISABLE_SANDBOX=1 escape hatch.
	fperms 4755 "${destdir}/chrome-sandbox"

	# Since v3.1623.3 the in-app update check compares upstream's latest
	# GitHub release against a stamp the packages write next to app.asar.
	# Without it the app assumes the -1 tag of its own version and reports
	# every patch release, this one included, as an update. The optional
	# "format" key only picks the README install section the button links
	# to; there is none for Gentoo, so leave it out (generic section).
	# Since v18.35363.2-2 Help -> About also shows this tag, plus the format
	# label only for the formats upstream knows, so it stays absent here.
	echo "{\"tag\":\"${MY_TAG}\"}" \
		> "${ED}${destdir}/resources/cdb-release.json" \
		|| die "failed to write release stamp"

	dobin "${S}/launcher/claude-desktop"

	# Since v2.26454.0 .mcpb/.dxt extensions and .skill files open in the
	# app: the official packages register the shared MIME types shipped
	# under resources/linux-mime/ and list them in the desktop entry, whose
	# -r1 copy added them to MimeType=; -r2 drops the Claude keyword.
	local mime="${S}/${MY_PN}/resources/linux-mime/com.anthropic.Claude.xml"
	[[ -f ${mime} ]] || die "linux-mime layout changed"
	insinto /usr/share/mime/packages
	doins "${mime}"
	newmenu "${FILESDIR}/com.anthropic.Claude-r2.desktop" \
		com.anthropic.Claude.desktop

	# Since v4.4212.0-5 the opt-in TPM access rule and its root helper
	# ship disabled inside the tree (resources/linux-udev/), joined in
	# v4.23118.0-6 by the KVM access rule, the vhost_vsock modules-load
	# file and their helper. Only the helpers' polkit actions are system
	# files, so that pkexec shows their own prompts and matches each
	# helper's absolute path. Nothing links a rule at install time; the
	# user turns them on and off in the app.
	local udev="${S}/${MY_PN}/resources/linux-udev"
	local policy=io.github.patrickjaja.claude-desktop-extra
	[[ -f ${udev}/${policy}.tpm-access.policy && -x ${udev}/cdb-tpm-access \
		&& -f ${udev}/70-claude-desktop-extra-tpm.rules \
		&& -f ${udev}/${policy}.kvm-access.policy \
		&& -x ${udev}/cdb-kvm-access \
		&& -f ${udev}/70-claude-desktop-extra-kvm.rules \
		&& -f ${udev}/claude-desktop-extra-vsock.conf ]] \
		|| die "linux-udev layout changed"
	insinto /usr/share/polkit-1/actions
	doins "${udev}/${policy}".{tpm,kvm}-access.policy

	# Since v1.30096.1 the tarball carries the official .deb's whole hicolor
	# icon tree (16 to 256) instead of a single 256x256 PNG; install every
	# size upstream ships.
	local icon size
	[[ -f ${S}/icons/hicolor/256x256/apps/${MY_PN}.png ]] \
		|| die "icon tree layout changed"
	for icon in "${S}"/icons/hicolor/*/apps/${MY_PN}.png; do
		size=${icon#*/icons/hicolor/}
		doicon -s "${size%%x*}" "${icon}"
	done

	dodoc "${S}/copyright"

	# Note: with USE=cowork the tarball bundles a virtiofsd under
	# resources/, but the app only uses it on Ubuntu 22.x (os-release
	# gate) -- on every other distro a system virtiofsd is required, hence
	# the RDEPEND. The OVMF firmware is found via the CLAUDE_OVMF_CODE_PATH
	# default seeded into the launcher above.
	#
	# Not registered: the GNOME Shell search provider v2.7032.0 registers in
	# upstream's .deb, .rpm, pacman and Nix packages. The tree now carries
	# Anthropic's own copy under resources/gnome-search-provider/ (the gjs
	# script plus its search-providers .ini and D-Bus .service), installed
	# with the rest of the tree, but neither file is linked into
	# /usr/share, so GNOME Shell never starts it and "claude-desktop
	# --diagnose" reports gjs as missing on a GNOME session.
}

pkg_postinst() {
	xdg_pkg_postinst

	if [[ -z ${REPLACING_VERSIONS} ]]; then
		elog "Upstream renamed the project from claude-desktop-bin to"
		elog "claude-desktop-extra. Installed paths and the app identity are"
		elog "unchanged, so shortcuts and portal grants stay valid. On first"
		elog "launch the app migrates the user config"
		elog "~/.config/Claude/claude-desktop-bin.jsonc (themes, feature-flag"
		elog "overrides) to claude-desktop-extra.jsonc, keeping the old file as a"
		elog "backup -- nothing to do by hand."
	fi

	elog "Computer Use is served by bundled first-party bridges on X11,"
	elog "wlroots compositors (Sway/Hyprland/Niri), GNOME Wayland and KDE"
	elog "Plasma Wayland -- no external tools are needed for those sessions."
	if use wayland; then
		elog "ydotool is only used on exotic Wayland compositors without a"
		elog "bundled bridge; there, ensure the ydotoold daemon is running."
	fi

	# Most of the optional packages below only matter for one feature each,
	# and which ones a given session actually needs depends on its desktop.
	# v2.7032.0's --diagnose answers that per host instead of by guesswork.
	elog "\"claude-desktop --diagnose\" reports each host tool the app execs"
	elog "(found, or found only via the PATH fallback), whether every Computer"
	elog "Use bridge runs here, and a closing list of problems found."

	# v2.7032.0-3 taught the launcher to read persistent Electron flags, so
	# menu and autostart launches can carry them too. The file's flags rank
	# between the launcher's own choices and the real command line, and a
	# --password-store= there also skips the keyring probe described at the
	# keyring optfeature below. Announce it once, to whoever has not seen it.
	local v show_flags=1 show_models=1 show_tpm=1 show_kvm=1 show_artifact=
	for v in ${REPLACING_VERSIONS}; do
		ver_test "${v}" -ge 2.9939.4 && show_flags=
		ver_test "${v}" -ge 2.31226.1_p2 && show_models=
		ver_test "${v}" -ge 4.4212.0_p5 && show_tpm=
		ver_test "${v}" -ge 4.23118.0_p6 && show_kvm=
		# Only 6.28899.6_p4 carried the patch set's own "Install as app".
		[[ ${v} == 6.28899.6_p4* ]] && show_artifact=1
	done
	if [[ -n ${show_artifact} ]]; then
		elog "\"Install as app\" now uses Claude's own implementation, which names"
		elog "its menu entries com.anthropic.Claude.ArtifactApp_<id>.desktop."
		elog "Artifacts installed as apps with 6.28899.6_p4 (artifact-<id>.desktop"
		elog "under ~/.local/share/applications) may need to be installed again"
		elog "from the app."
	fi
	if [[ -n ${show_flags} ]]; then
		elog "Persistent Electron/Chromium flags for every launch (menu and"
		elog "autostart included) go in ~/.config/claude-desktop-flags.conf,"
		elog "honoring \$XDG_CONFIG_HOME: one or more flags per line, # comments."
	fi

	# Announce the opt-in custom models feature once, like the flags file.
	if [[ -n ${show_models} ]]; then
		elog "Models from Anthropic-compatible endpoints (OpenRouter, LiteLLM,"
		elog "DeepSeek, ...) can be added to the Code tab's model picker under"
		elog "Settings -> Extra -> Models. The feature is off by default."
	fi

	# The in-app Hardware Buddy (Nibblet) BLE scan works on Linux since
	# v1.22209.3-4, which armed the BLE transport at the feature-store
	# level and enabled Chromium's Web Bluetooth Blink feature in the
	# launcher; it needs a running bluetoothd (upstream Suggests).
	optfeature "Hardware Buddy (Nibblet) Bluetooth pairing" net-wireless/bluez

	# v20.3155.1: Quick write mutes other sound while dictating (Settings ->
	# Desktop app, on by default). The native binding dlopens libpulse.so.0
	# and needs a PulseAudio server -- pipewire[sound-server] or
	# pulseaudio-daemon; without the library the muting is skipped.
	optfeature "muting other sound while Quick write dictates" \
		media-libs/libpulse

	# v1.32352.1 added flag-gated Remote Control and remote SSH session
	# backends. Their default transport spawns the system "ssh" off PATH
	# (and reads its config via "ssh -G"); the app also bundles the ssh2
	# JS library, which a kill-switch flag can force instead, so OpenSSH
	# stays optional rather than an RDEPEND. Since v2.42304.0 the system
	# client's password and passphrase prompts reach the app through the
	# bundled resources/claude-ssh-askpass helper.
	optfeature "Remote Control / remote SSH sessions via the OpenSSH client" \
		net-misc/openssh

	# v1.46388.2 gained a Linux sandbox for the Code tab's Claude Code
	# runs. It is auto-detected off PATH (the admin-only managed setting
	# "bwrapPath" overrides the lookup) and only engages once an
	# admin-managed egress allowlist or allowedWorkspaceFolders is
	# configured -- without bwrap those sessions fall back to prompting
	# for shell reads instead of confining them, so this is optional.
	# Since v2.2553.1 a local session that needs the sandbox and cannot
	# find one fails with an explicit sandbox_required_unavailable rather
	# than a generic crash, and since v2.26454.0 upstream lists bubblewrap
	# with socat (an RDEPEND here already) as what such a policy needs.
	optfeature "sandboxed Claude Code runs under a managed policy" \
		sys-apps/bubblewrap

	# v2.7032.0 made the Chrome import's keyring helpers resolvable off
	# PATH as well: secret-tool (app-crypt/libsecret builds it
	# unconditionally) on libsecret desktops. On KDE, v18.19841.1 replaced
	# the kwallet-query call with a D-Bus request from the native binding
	# to kwalletd; kde-frameworks/kwallet-runtime provides both. Without
	# them the import still runs but silently skips every keyring-encrypted
	# cookie.
	optfeature "Chrome cookie import from an unlocked keyring" \
		app-crypt/libsecret kde-frameworks/kwallet-runtime

	# Chromium derives its os_crypt backend from XDG_CURRENT_DESKTOP and
	# falls back to basic_text on every desktop it does not map to a keyring
	# (Hyprland, Sway, niri, COSMIC, and XFCE/LXQt by policy): safeStorage
	# then reports encryption unavailable, the OAuth token is not persisted
	# and each start lands on /login. v1.49585.0-5 made the launcher probe
	# org.freedesktop.secrets on the session bus and pass
	# --password-store=gnome-libsecret when something answers, which fixes
	# those desktops -- but only if a provider is actually running, and the
	# branch that used to be silent now says so in launcher.log. v1.49585.0
	# also added a remembered-SSH-password store that refuses to save
	# without a real keyring backend. KDE needs no extra package here: its
	# kwallet is what Chromium already maps to.
	optfeature "persistent sign-in and stored SSH passwords via a keyring" \
		gnome-base/gnome-keyring kde-frameworks/kwallet \
		"app-admin/keepassxc[keyring]"

	# v4.4212.0-5: cloud Cowork and Dispatch only get this computer's
	# Computer Use when the app can keep its device key in the TPM, which
	# needs read/write on /dev/tpmrm0. v4.23118.0-6 added the same for the
	# local Cowork VM's /dev/kvm and /dev/vhost-vsock. The Enable/Disable
	# TPM and KVM access buttons under Settings -> Extra -> Cowork (Linux)
	# run the bundled helpers through pkexec; without polkit, run them with
	# sudo instead. Since v4.23118.0-6 "disable" clears the device node's
	# ACL with setfacl and refuses to change anything without it.
	optfeature "TPM/KVM access buttons (Settings -> Extra -> Cowork (Linux))" \
		sys-auth/polkit
	optfeature "turning TPM or KVM access off again (setfacl)" sys-apps/acl
	if [[ -n ${show_tpm} ]]; then
		elog "Cloud Cowork and Dispatch reach this computer's Computer Use only"
		elog "with access to /dev/tpmrm0. To grant it to the active seat user"
		elog "through an opt-in udev rule, use Settings -> Extra -> Cowork (Linux)"
		elog "or run:"
		elog "  /usr/lib/${MY_PN}/resources/linux-udev/cdb-tpm-access enable"
		elog "as root (\"disable\" removes the rule again). Without a logind seat,"
		elog "add the user to the tss group instead."
	fi
	if use cowork && [[ -n ${show_kvm} ]]; then
		elog "The local Cowork VM needs read/write on /dev/kvm and"
		elog "/dev/vhost-vsock. To grant both to the active seat user through an"
		elog "opt-in udev rule (and load vhost_vsock at boot), use Settings ->"
		elog "Extra -> Cowork (Linux) -> Enable KVM access, or run:"
		elog "  /usr/lib/${MY_PN}/resources/linux-udev/cdb-kvm-access enable"
		elog "as root (\"disable\" removes it again), then restart the app."
	fi
}
