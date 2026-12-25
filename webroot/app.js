/* HyperWing WebUI - self-contained local interface, no inline scripts. */
(function () {
  "use strict";

  var BIN_CANDIDATES = [
    "/data/adb/modules/hyperwing/bin/hyperwing",
    "/data/adb/modules_update/hyperwing/bin/hyperwing",
    "/data/adb/ksu/modules/hyperwing/bin/hyperwing",
    "/data/adb/ap/modules/hyperwing/bin/hyperwing"
  ];

  var $ = function (id) { return document.getElementById(id); };
  var state = {};
  var busy = false;
  var modalMode = null;
  var pendingOverrideId = null;
  var pollTimer = null;
  var lastLog = "";
  var editDirty = { extra_packages: false, disabled_packages: false };

  function shellQuote(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'";
  }

  function hasBridge() {
    return !!(window.ksu && typeof window.ksu.exec === "function");
  }

  var BIN_PREAMBLE = 'BIN=""; for d in ' + BIN_CANDIDATES.map(shellQuote).join(" ") +
    '; do if [ -f "$d" ]; then BIN="$d"; break; fi; done; ' +
    'if [ -z "$BIN" ]; then BIN=$(find /data/adb -maxdepth 4 -path "*/hyperwing/bin/hyperwing" 2>/dev/null | head -n 1); fi; ' +
    'if [ -z "$BIN" ]; then echo "HyperWing binary not found" >&2; exit 127; fi; ' +
    'sh "$BIN" ';

  function bridgeExec(cmd) {
    return new Promise(function (resolve, reject) {
      if (!hasBridge()) {
        reject(new Error("WebUI bridge unavailable"));
        return;
      }
      var settled = false;
      var cbName = "hwcb_" + Date.now() + "_" + Math.floor(Math.random() * 1e6);
      var timer = setTimeout(function () {
        if (settled) return;
        settled = true;
        try { delete window[cbName]; } catch (e) { window[cbName] = undefined; }
        reject(new Error("Command timed out"));
      }, 45000);

      function finish(err, out, stderr) {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        try { delete window[cbName]; } catch (e) { window[cbName] = undefined; }
        if (err) reject(new Error(stderr || out || ("exit " + err)));
        else resolve(String(out || "").replace(/\r/g, ""));
      }

      window[cbName] = function (errno, stdout, stderr) {
        finish(Number(errno) || 0, stdout, stderr);
      };

      try {
        var ret = window.ksu.exec(cmd, "{}", cbName);
        if (ret && typeof ret.then === "function") {
          ret.then(function (r) {
            if (r && typeof r === "object" && ("errno" in r || "stdout" in r)) {
              finish(Number(r.errno) || 0, r.stdout, r.stderr);
            } else {
              finish(0, typeof r === "string" ? r : String(r || ""), "");
            }
          }, function (e) {
            finish(1, "", (e && e.message) || String(e));
          });
        } else if (typeof ret === "string") {
          finish(0, ret, "");
        }
      } catch (e) {
        try {
          var ret2 = window.ksu.exec(cmd);
          if (ret2 && typeof ret2.then === "function") {
            ret2.then(function (r) {
              if (r && typeof r === "object") finish(Number(r.errno) || 0, r.stdout, r.stderr);
              else finish(0, String(r || ""), "");
            }, function (e2) { finish(1, "", (e2 && e2.message) || String(e2)); });
          } else {
            finish(0, String(ret2 || ""), "");
          }
        } catch (e3) {
          finish(1, "", (e3 && e3.message) || String(e3));
        }
      }
    });
  }

  function hw(args) {
    return bridgeExec(BIN_PREAMBLE + args);
  }

  function parseKv(text) {
    var out = {};
    String(text || "").split("\n").forEach(function (line) {
      if (!line) return;
      var i = line.indexOf("=");
      if (i <= 0) return;
      out[line.slice(0, i)] = line.slice(i + 1);
    });
    return out;
  }

  function toast(msg, kind) {
    var el = $("toast");
    el.textContent = msg;
    el.className = "toast" + (kind ? " " + kind : "");
    el.classList.remove("hidden");
    clearTimeout(toast._t);
    toast._t = setTimeout(function () { el.classList.add("hidden"); }, 3600);
  }

  function setBusy(v) {
    busy = v;
    document.body.classList.toggle("busy", v);
  }

  function showBridgeWarning(show) {
    $("bridgeWarning").classList.toggle("hidden", !show);
  }

  function disableControls(disabled) {
    document.querySelectorAll("button, input, select").forEach(function (el) {
      if (el.id === "modalConfirm" || el.id === "modalCancel" || el.id === "modalOk") return;
      if (disabled) {
        el.dataset.hwDisabled = el.disabled ? "1" : "0";
        el.disabled = true;
      } else if (el.dataset.hwDisabled !== undefined) {
        el.disabled = el.dataset.hwDisabled === "1";
        delete el.dataset.hwDisabled;
      }
    });
  }

  function render() {
    var enabled = state.enabled === "1";
    var active = state.active || "normal";
    var mode = state.thermal_mode || "B";
    var manual = state.manual === "1";
    var daemonRunning = state.daemon === "running";

    $("version").textContent = state.version || "-";
    $("enabled").checked = enabled;
    $("auto_detect").checked = state.auto_detect === "1";
    $("auto_discover").checked = state.auto_discover === "1";
    $("notify").checked = state.notify === "1";
    $("screen_off_restore").checked = state.screen_off_restore === "1";
    if (document.activeElement !== $("strict_hold")) $("strict_hold").value = state.strict_hold || "auto";
    ["bgmi", "pubgm", "newstate"].forEach(function (g) {
      var el = $("game_mode_" + g);
      if (el && document.activeElement !== el) el.value = state["game_mode_" + g] || "default";
    });
    $("helper_gpu").checked = state.helper_gpu === "1";
    $("helper_brightness").checked = state.helper_brightness === "1";
    $("helper_charge").checked = state.helper_charge === "1";
    $("schedutil_tune").checked = state.schedutil_tune === "1";
    $("extra_tweaks").checked = state.extra_tweaks === "1";

    var cap = Number(state.brightness_cap_pct || 70);
    if (document.activeElement !== $("brightness_cap_pct")) $("brightness_cap_pct").value = String(cap);
    $("brightnessVal").textContent = $("brightness_cap_pct").value;
    $("brightnessFields").classList.toggle("hidden", state.helper_brightness !== "1");
    if (document.activeElement !== $("charge_current_ma")) $("charge_current_ma").value = state.charge_current_ma || "1500";
    if (document.activeElement !== $("charge_limit_pct")) $("charge_limit_pct").value = state.charge_limit_pct || "80";
    $("chargeFields").classList.toggle("hidden", state.helper_charge !== "1");
    ["extra_packages", "disabled_packages"].forEach(function (id) {
      if (document.activeElement !== $(id) && !editDirty[id]) $(id).value = state[id] || "";
    });

    // Status pill and hero
    var pill = $("statusPill");
    var heroState = $("heroState");
    var heroSub = $("heroSub");
    if (!enabled) {
      pill.className = "pill pill-off"; pill.textContent = "Disabled";
      heroState.className = "hero-state"; heroState.textContent = "HyperWing is off";
      heroSub.textContent = "No profiles will be applied while the master switch is off.";
    } else if (active === "game") {
      pill.className = "pill pill-game"; pill.textContent = "Game mode";
      heroState.className = "hero-state game";
      heroState.textContent = "Gaming mode " + (state.active_mode || mode) + (manual ? " (manual)" : "");
      heroSub.textContent = (state.active_pkg || "-") + " · profile " + (state.active_profile || "default");
    } else {
      pill.className = "pill pill-ready"; pill.textContent = "Normal";
      heroState.className = "hero-state"; heroState.textContent = "Normal mode";
      heroSub.textContent = "Stock values restored. Waiting for a supported PUBG variant in the foreground.";
    }

    $("stDaemon").textContent = daemonRunning ? "Running" : "Stopped";
    $("stFg").textContent = state.current_fg && state.current_fg !== "-" ? state.current_fg : "Unknown";
    $("stProfile").textContent = active === "game"
      ? (state.active_mode || "-") + " / " + (state.active_profile || "default")
      : "Normal";
    $("stDevice").textContent = (state.model || "?") + " / " + (state.device || "?");

    $("manualBanner").classList.toggle("hidden", !(manual && active === "game"));
    $("applyNowBtn").textContent = active === "game" ? "Reapply gaming now" : "Apply gaming now";
    $("applyNowBtn").disabled = !enabled;

    // Mode cards
    document.querySelectorAll(".mode-card").forEach(function (card) {
      var m = card.getAttribute("data-mode");
      var selected = m === mode;
      card.classList.toggle("selected", selected);
      card.setAttribute("aria-checked", selected ? "true" : "false");
    });
    var note = $("modeNote");
    note.textContent = (state.mode_label || ("Mode " + mode)) + ": " + (state.mode_desc || "");
    note.classList.toggle("danger", mode === "C");

    // Helper status lines
    var gpuBackend = state.gpu_backend || "none";
    $("gpuBackend").textContent = "GPU backend: " + gpuBackend + (gpuBackend === "none" ? " (helper inactive on this setup)" : "");
    $("blStatus").textContent = state.backlight_available === "1"
      ? "Backlight node available" : "Backlight node not found - helper inactive";
    $("chargeStatus").textContent = state.charge_current_available === "1"
      ? "Current-limit node available"
      : (state.charge_pause_available === "1" ? "Charge pause node available" : "No supported charger node - helper inactive");

    // Package chips
    var pkgs = (state.game_packages || "").trim().split(/\s+/).filter(Boolean);
    var installed = (state.installed_games || "").trim().split(/\s+/).filter(Boolean);
    var chips = $("packageChips");
    chips.textContent = "";
    if (!pkgs.length) {
      var empty = document.createElement("span");
      empty.className = "chips-empty";
      empty.textContent = "No game packages configured.";
      chips.appendChild(empty);
    } else {
      pkgs.forEach(function (p) {
        var chip = document.createElement("span");
        chip.className = "chip" + (installed.indexOf(p) >= 0 ? " installed" : "");
        chip.textContent = p;
        chip.title = installed.indexOf(p) >= 0 ? "Installed on device" : "Known variant (not installed or not detected)";
        chips.appendChild(chip);
      });
    }

    // Diagnostics
    $("diagSconfig").textContent = state.sconfig_path || "-";
    $("diagSconfigCur").textContent = state.sconfig_current || "-";
    $("diagGpuLock").textContent = state.gpu_lock || "-";
    $("diagScreen").textContent = state.screen_on === "0" ? "Off" : "On";
    var bat = (state.battery_capacity || "-") + "%";
    if (state.battery_temp && state.battery_temp !== "-") {
      var t = Number(state.battery_temp);
      if (isFinite(t)) bat += " · " + (t > 200 ? (t / 10).toFixed(1) : t.toFixed(1)) + "°C";
    }
    $("diagBattery").textContent = bat;
    $("diagKernel").textContent = state.kernel || "-";
    $("diagState").textContent = state.state_dir || "-";
  }

  function refreshState() {
    if (!hasBridge()) return Promise.resolve();
    return hw("ui-state").then(function (out) {
      var next = parseKv(out);
      if (Object.keys(next).length) state = next;
      render();
    });
  }

  function refreshLog() {
    if (!hasBridge()) return Promise.resolve();
    return hw("log 80").then(function (out) {
      lastLog = out || "(no log yet)";
      $("logBox").textContent = lastLog;
      $("logBox").scrollTop = $("logBox").scrollHeight;
    }).catch(function (e) {
      $("logBox").textContent = "Could not read log: " + e.message;
    });
  }

  function setConfig(key, value, quiet) {
    if (!hasBridge()) return Promise.resolve(false);
    return hw("config set " + shellQuote(key) + " " + shellQuote(String(value)))
      .then(function () {
        if (!quiet) toast(key + " = " + value, "ok");
        return refreshState().then(function () { return true; });
      })
      .catch(function (e) {
        toast("Failed: " + e.message, "error");
        return refreshState().then(function () { return false; });
      });
  }

  function bindToggle(id, key, after) {
    $(id).addEventListener("change", function (ev) {
      var val = ev.target.checked ? "1" : "0";
      state[key] = val;
      render();
      setConfig(key, val).then(function (ok) {
        if (!ok && typeof after === "function") after(false);
      });
    });
  }

  function openExtremeModal(overrideId) {
    modalMode = "C";
    pendingOverrideId = overrideId || null;
    if (pendingOverrideId) {
      var name = pendingOverrideId.replace("game_mode_", "").toUpperCase();
      $("modalTitle").textContent = "Enable Extreme for " + name + "?";
      $("modalBody").textContent = "This profile will automatically use Extreme mode whenever it is in front. Extreme relaxes thermal policy beyond the relaxed gaming profile. The Redmi K50i can heat up quickly, throttle, drain battery faster, degrade the battery over time, or shut down unexpectedly. Use only with active cooling and at your own risk.";
    } else {
      $("modalTitle").textContent = "Enable Extreme mode?";
      $("modalBody").textContent = "Extreme mode relaxes thermal policy beyond the relaxed gaming profile. The Redmi K50i can heat up quickly, throttle, drain battery faster, degrade the battery over time, or shut down unexpectedly. Use only with active cooling and at your own risk.";
    }
    $("modalConfirm").checked = false;
    $("modalOk").disabled = true;
    $("modal").classList.remove("hidden");
  }

  function closeModal() {
    modalMode = null;
    $("modal").classList.add("hidden");
    if (pendingOverrideId) {
      var el = $(pendingOverrideId);
      if (el) el.value = state[pendingOverrideId] || "default";
      pendingOverrideId = null;
    }
    // Reset visual selection to the still-active mode.
    document.querySelectorAll(".mode-card").forEach(function (card) {
      var selected = card.getAttribute("data-mode") === (state.thermal_mode || "B");
      card.classList.toggle("selected", selected);
      card.setAttribute("aria-checked", selected ? "true" : "false");
    });
  }

  function selectMode(m) {
    if (m === state.thermal_mode) return;
    if (m === "C") {
      openExtremeModal();
      return;
    }
    setConfig("thermal_mode", m).then(function (ok) {
      if (ok) toast("Thermal mode set to " + m, "ok");
    });
  }

  function confirmExtreme() {
    if (!$("modalConfirm").checked) return;
    var overrideId = pendingOverrideId;
    pendingOverrideId = null;
    closeModal();
    setBusy(true);
    if (overrideId) {
      setConfig(overrideId, "C", true).then(function (ok) {
        setBusy(false);
        var el = $(overrideId);
        if (!ok && el) el.value = state[overrideId] || "default";
        if (ok) toast("Extreme enabled for " + overrideId.replace("game_mode_", "").toUpperCase() + ". Use active cooling.", "ok");
      });
      return;
    }
    setConfig("thermal_mode", "C", true).then(function (ok) {
      setBusy(false);
      if (ok) toast("Extreme mode enabled. Use active cooling.", "ok");
    });
  }

  function applyNow() {
    if (!hasBridge()) return;
    setBusy(true);
    hw("apply game --manual").then(function (out) {
      toast((out || "Gaming profile applied.").trim(), "ok");
    }).catch(function (e) {
      toast(e.message || "Apply failed", "error");
    }).then(function () {
      setBusy(false);
      return refreshState();
    });
  }

  function restoreNormal() {
    if (!hasBridge()) return;
    setBusy(true);
    hw("apply normal").then(function () {
      toast("Normal mode restored", "ok");
    }).catch(function (e) {
      toast(e.message || "Restore failed", "error");
    }).then(function () {
      setBusy(false);
      return refreshState();
    });
  }

  function rescan() {
    if (!hasBridge()) return;
    setBusy(true);
    hw("scan").then(function (out) {
      toast("Device and packages rescanned", "ok");
      $("logBox").textContent = out || "";
      lastLog = out || "";
    }).catch(function (e) {
      toast("Rescan failed: " + e.message, "error");
    }).then(function () {
      setBusy(false);
      return refreshState();
    });
  }

  function savePackageList(id) {
    var val = $(id).value.trim();
    editDirty[id] = false;
    setConfig(id, val, true).then(function (ok) {
      if (ok) toast(id.replace("_", " ") + " saved", "ok");
    });
  }

  function initEvents() {
    $("refreshBtn").addEventListener("click", function () {
      refreshState().then(refreshLog).then(function () { toast("State refreshed"); });
    });
    $("rescanBtn").addEventListener("click", rescan);
    $("applyNowBtn").addEventListener("click", applyNow);
    $("restoreBtn").addEventListener("click", restoreNormal);
    $("manualRestoreBtn").addEventListener("click", restoreNormal);
    $("logRefreshBtn").addEventListener("click", function () { refreshLog().then(function () { toast("Log refreshed"); }); });
    $("notifyTestBtn").addEventListener("click", function () {
      hw("notify test").then(function (out) { toast((out || "Notification tested").trim(), "ok"); })
        .catch(function (e) { toast("Notification failed: " + e.message, "error"); });
    });

    bindToggle("enabled", "enabled");
    bindToggle("auto_detect", "auto_detect");
    bindToggle("auto_discover", "auto_discover");
    bindToggle("notify", "notify");
    bindToggle("screen_off_restore", "screen_off_restore");
    bindToggle("helper_gpu", "helper_gpu");
    bindToggle("helper_brightness", "helper_brightness");
    bindToggle("helper_charge", "helper_charge");
    bindToggle("schedutil_tune", "schedutil_tune");
    bindToggle("extra_tweaks", "extra_tweaks");

    $("brightness_cap_pct").addEventListener("input", function () {
      $("brightnessVal").textContent = $("brightness_cap_pct").value;
    });
    $("brightness_cap_pct").addEventListener("change", function () {
      setConfig("brightness_cap_pct", $("brightness_cap_pct").value);
    });
    $("charge_current_ma").addEventListener("change", function () {
      var v = parseInt($("charge_current_ma").value, 10);
      if (!isFinite(v) || v < 100 || v > 10000) {
        toast("Current cap must be 100-10000 mA", "error");
        $("charge_current_ma").value = state.charge_current_ma || "1500";
        return;
      }
      setConfig("charge_current_ma", String(v));
    });
    $("charge_limit_pct").addEventListener("change", function () {
      var v = parseInt($("charge_limit_pct").value, 10);
      if (!isFinite(v) || v < 50 || v > 100) {
        toast("Pause threshold must be 50-100%", "error");
        $("charge_limit_pct").value = state.charge_limit_pct || "80";
        return;
      }
      setConfig("charge_limit_pct", String(v));
    });

    ["extra_packages", "disabled_packages"].forEach(function (id) {
      $(id).addEventListener("input", function () { editDirty[id] = true; });
      $(id).addEventListener("change", function () { savePackageList(id); });
      $(id).addEventListener("blur", function () {
        if (editDirty[id] && $(id).value.trim() !== (state[id] || "")) savePackageList(id);
        else editDirty[id] = false;
      });
    });

    ["strict_hold", "game_mode_bgmi", "game_mode_pubgm", "game_mode_newstate"].forEach(function (id) {
      $(id).addEventListener("change", function () {
        if (id.indexOf("game_mode_") === 0 && $(id).value === "C" && state[id] !== "C") {
          openExtremeModal(id);
          return;
        }
        setConfig(id, $(id).value);
      });
    });

    document.querySelectorAll(".mode-card").forEach(function (card) {
      card.addEventListener("click", function () {
        if (busy) return;
        selectMode(card.getAttribute("data-mode"));
      });
    });

    $("modalConfirm").addEventListener("change", function () {
      $("modalOk").disabled = !$("modalConfirm").checked;
    });
    $("modalCancel").addEventListener("click", closeModal);
    $("modalOk").addEventListener("click", confirmExtreme);
    $("modal").addEventListener("click", function (ev) {
      if (ev.target === $("modal")) closeModal();
    });
    document.addEventListener("keydown", function (ev) {
      if (ev.key === "Escape" && modalMode) closeModal();
    });
  }

  function startPolling() {
    if (pollTimer) clearInterval(pollTimer);
    pollTimer = setInterval(function () {
      if (busy || modalMode || document.hidden) return;
      var ae = document.activeElement;
      if (ae && (ae.tagName === "INPUT" || ae.tagName === "TEXTAREA" || ae.tagName === "SELECT")) return;
      refreshState().catch(function () {});
    }, 5000);
  }

  function init() {
    initEvents();
    if (!hasBridge()) {
      showBridgeWarning(true);
      disableControls(true);
      $("statusPill").className = "pill pill-warn";
      $("statusPill").textContent = "No bridge";
      $("heroState").textContent = "WebUI bridge unavailable";
      $("heroSub").textContent = "Open from KernelSU, APatch or MMRL WebUI host.";
      $("logBox").textContent = "The WebUI needs the root manager's JavaScript bridge to run the HyperWing CLI.";
      return;
    }
    setBusy(true);
    refreshState().then(function () {
      setBusy(false);
      return refreshLog();
    }).catch(function (e) {
      setBusy(false);
      toast("Failed to read state: " + e.message, "error");
    });
    startPolling();
  }

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init);
  else init();
})();
