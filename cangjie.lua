--[[
    Cangjie programming language (华为仓颉) for VMR.
    HYBRID architecture (v0.5) — the stable channel is split into three tiers by
    version range, each served the way that suits it best:

      1. 1.3.0-alpha and newer  -> NIGHTLY channel (GitCode `Cangjie/nightly_build`,
         crawled live). Left untouched: these pre-release/rolling builds already
         come from the nightly repo, so the stable channel must NOT claim them.
      2. 1.0.0 .. 1.2.x (LTS/STS, the重点) -> DYNAMIC discovery from the official
         download centre's hashed JS bundle. Auto-follows every new 1.x release
         with zero plugin edits.
      3. 0.53.x (legacy)        -> STATIC table. Their asset names
         (`Cangjie-<ver>-<os>_<arch>.tar.gz`) do not carry the version where a
         filename parser can recover it, so they stay pinned.

    The static table is ALSO used as an offline fallback for tier 2: if live
    discovery fails (no network / CDN changed), known 1.0.x-1.2.x builds are
    still served, so `vmr install cangjie` never regresses.

    All stable+legacy builds are served by an anonymous, key-signed endpoint:
      https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267&fileName=<name>&objectKey=<key>
    Nightly builds come from:
      https://gitcode.com/Cangjie/nightly_build

    Each SDK archive extracts to a single top-level `cangjie/` directory holding
    `bin/` (cjc, cjc-frontend), `lib/`, `runtime/`, `modules/`, `envsetup.sh`.
    The installer config below mirrors envsetup.sh (CANGJIE_HOME + PATH).
--]]

local C = dofile(__vmr_plugin_dir .. "/_vmr_common.lua")

sdk_name = "cangjie"
plugin_name = "cangjie"
plugin_version = "0.7"
homepage = "https://cangjie-lang.cn/"

ic = C.installer({
    flag_files    = { windows = { "bin" }, darwin = { "bin" }, linux = { "bin" } },
    binary_dirs   = { windows = { { "bin" } }, darwin = { { "bin" } }, linux = { { "bin" } } },
    additional_envs = { { name = "CANGJIE_HOME", value = {} } },
})

-- ---------------------------------------------------------------------------
-- Stable (tier 2 dynamic + tier 3 static) download endpoint
-- ---------------------------------------------------------------------------

local DOWN_BASE = "https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267"
local CDN_BASE  = "https://csdnimg.cn/release/devpress-cangjie/public/js/chunk/"

-- Dynamic-discovery window (tier 2, the 重点). Only stable builds whose parsed
-- version satisfies  min_ver <= v <= max_ver  are accepted. Anything above
-- `max_ver` (1.3.0-alpha, 1.3.0, ...) is left to the nightly channel, and
-- anything below `min_ver` (0.53.x) is served by the legacy static table.
local DYNAMIC_MIN = "1.0.0"
local DYNAMIC_MAX = "1.2.999"

-- Tier 3 legacy 0.53.x builds (static): { display_version, vmr_os, vmr_arch,
-- fileName, objectKey }. Names defeat filename parsing -> pin explicitly.
local LEGACY = {
    { "0.53.13", "linux",   "amd64", "Cangjie-0.53.13-linux_x64.tar.gz",      "6719f1eb3af6947e3c6af327" },
    { "0.53.13", "linux",   "arm64", "Cangjie-0.53.13-linux_aarch64.tar.gz",  "6719f1ec3af6947e3c6af328" },
    { "0.53.13", "darwin",  "amd64", "Cangjie-0.53.13-darwin_x64.tar.gz",     "6719f1c13af6947e3c6af325" },
    { "0.53.13", "darwin",  "arm64", "Cangjie-0.53.13-darwin_aarch64.tar.gz", "6719f1b33af6947e3c6af322" },
    { "0.53.13", "windows", "amd64", "Cangjie-0.53.13-windows_x64.zip",       "6719f1e13af6947e3c6af326" },
    { "0.53.18", "linux",   "amd64", "Cangjie-0.53.18-linux_x64.tar.gz",      "67a2c8976a75297d1cdc1d4c" },
    { "0.53.18", "linux",   "arm64", "Cangjie-0.53.18-linux_aarch64.tar.gz",  "67a2c8606a75297d1cdc1d48" },
    { "0.53.18", "darwin",  "amd64", "Cangjie-0.53.18-darwin_x64.tar.gz",     "67a2c8976a75297d1cdc1d4d" },
    { "0.53.18", "darwin",  "arm64", "Cangjie-0.53.18-darwin_aarch64.tar.gz", "67a2c88e6a75297d1cdc1d4b" },
    { "0.53.18", "windows", "amd64", "Cangjie-0.53.18-windows_x64.zip",       "67a2c8a26a75297d1cdc1d4e" },
}

-- Offline fallback for tier 2 (1.0.0 .. 1.2.x), used only when live discovery
-- yields nothing. Same shape as LEGACY.
local FALLBACK_1X = {
    { "1.0.0", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.0.tar.gz",        "68637fc53bcda926055851db" },
    { "1.0.0", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.0.tar.gz",    "68637e793bcda926055851da" },
    { "1.0.0", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.0.tar.gz",      "68637e5c3bcda926055851d9" },
    { "1.0.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.0.zip",         "6863801f3bcda926055851dc" },
    { "1.0.1", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.1.tar.gz",        "68a67996d1b22272d50f15f2" },
    { "1.0.1", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.1.tar.gz",    "68a67947d1b22272d50f15f1" },
    { "1.0.1", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.1.tar.gz",      "68a677f8d1b22272d50f15ed" },
    { "1.0.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.1.zip",         "68a6780fd1b22272d50f15ee" },
    { "1.0.3", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.3.tar.gz",        "68e725c23115f673ef1280fc" },
    { "1.0.3", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.3.tar.gz",    "68e7251a3115f673ef1280fb" },
    { "1.0.3", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.3.tar.gz",      "68e724fb3115f673ef1280f9" },
    { "1.0.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.3.exe",         "68e724d33115f673ef1280f8" },
    { "1.0.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.3.zip",         "68e725043115f673ef1280fa" },
    { "1.0.4", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.4.tar.gz",        "691154b9a1061e7e7ef142dd" },
    { "1.0.4", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.4.tar.gz",    "691155b0a1061e7e7ef142e0" },
    { "1.0.4", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.4.tar.gz",      "6911551ca1061e7e7ef142df" },
    { "1.0.4", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.4.exe",         "691154a3a1061e7e7ef142dc" },
    { "1.0.4", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.4.zip",         "691154c8a1061e7e7ef142de" },
    { "1.0.5", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.5.tar.gz",        "698acf46bd66ae22b62330b0" },
    { "1.0.5", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.5.tar.gz",    "698acfa3bd66ae22b62330b1" },
    { "1.0.5", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.5.tar.gz",      "698acea5bd66ae22b62330ae" },
    { "1.0.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.5.exe",         "698ace98bd66ae22b62330ad" },
    { "1.0.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.5.zip",         "698acebfbd66ae22b62330af" },
    { "1.0.6", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.6.tar.gz",        "6afec29905b3c57676e0280e" },
    { "1.0.6", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.6.tar.gz",    "6afec29a05b3c57676e0280f" },
    { "1.0.6", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.6.tar.gz",      "6afec28305b3c57676e0280d" },
    { "1.0.6", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.6.exe",         "6afec27605b3c57676e0280c" },
    { "1.0.6", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.6.zip",         "6afec29b05b3c57676e02810" },
    { "1.1.0", "linux",   "amd64", "cangjie-sdk-linux-x64-1.1.0.tar.gz",        "69e9d50c21f5a8178d6fd219" },
    { "1.1.0", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.1.0.tar.gz",      "69e9d37021f5a8178d6fd216" },
    { "1.1.0", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.1.0.tar.gz",      "69eac73121f5a8178d6fd21b" },
    { "1.1.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.0.exe",         "69e9d10221f5a8178d6fd210" },
    { "1.1.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.0.zip",         "69e9d12b21f5a8178d6fd213" },
    { "1.1.3", "linux",   "amd64", "cangjie-sdk-linux-x64-1.1.3.tar.gz",        "6a19349d21f5a8178d6fd22b" },
    { "1.1.3", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.1.3.tar.gz",    "6a19350321f5a8178d6fd22c" },
    { "1.1.3", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.1.3.tar.gz",      "6a19312721f5a8178d6fd225" },
    { "1.1.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.3.exe",         "6a192ae321f5a8178d6fd21f" },
    { "1.1.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.3.zip",         "6a192b2521f5a8178d6fd222" },
    { "1.1.5", "linux",   "amd64", "cangjie-sdk-linux-x64-1.1.5.tar.gz",        "6af2e977e4bd101f57762f70" },
    { "1.1.5", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.1.5.tar.gz",    "6af2e781e4bd101f57762f6d" },
    { "1.1.5", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.1.5.tar.gz",      "6af2e393e4bd101f57762f68" },
    { "1.1.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.5.exe",         "6af2e010e4bd101f57762f62" },
    { "1.1.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.5.zip",         "6af2e042e4bd101f57762f65" },
    { "1.2.0", "linux",   "amd64", "cangjie-sdk-linux-x64-1.2.0.tar.gz",        "6ab1e26eece1f87ff5befa73" },
    { "1.2.0", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.2.0.tar.gz",    "6ab1e26eece1f87ff5befa72" },
    { "1.2.0", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.2.0.tar.gz",      "6ab1e6451320215435b23d52" },
    { "1.2.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.0.exe",         "6ab1eab0e4bd101f57762f5b" },
    { "1.2.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.0.zip",         "6ab1eafae4bd101f57762f5e" },
    { "1.2.1", "linux",   "amd64", "cangjie-sdk-linux-x64-1.2.1.tar.gz",        "6af2edbae4bd101f57762f7c" },
    { "1.2.1", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.2.1.tar.gz",    "6af2edbbe4bd101f57762f7d" },
    { "1.2.1", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.2.1.tar.gz",      "6af2ec43e4bd101f57762f78" },
    { "1.2.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.1.exe",         "6af2ea90e4bd101f57762f72" },
    { "1.2.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.1.zip",         "6af2eb3ce4bd101f57762f75" },
}

-- ---------------------------------------------------------------------------
-- Version helpers
-- ---------------------------------------------------------------------------

-- Split "1.2.1" -> { 1, 2, 1 } (numeric segments only, prerelease suffix dropped
-- from the last segment so "1.3.0-alpha" -> { 1, 3, 0 }).
local function parse_ver(v)
    local parts = {}
    for seg in string.gmatch(tostring(v), "%d+") do
        table.insert(parts, tonumber(seg) or 0)
    end
    return parts
end

-- Full three-way compare of dotted numeric versions.
local function ver_cmp(a, b)
    local pa, pb = parse_ver(a), parse_ver(b)
    local n = math.max(#pa, #pb)
    for i = 1, n do
        local x, y = pa[i] or 0, pb[i] or 0
        if x < y then return -1 end
        if x > y then return 1 end
    end
    return 0
end

-- Tier-2 membership: 1.0.0 <= v <= 1.2.999
local function in_dynamic_range(v)
    return ver_cmp(v, DYNAMIC_MIN) >= 0 and ver_cmp(v, DYNAMIC_MAX) <= 0
end

-- ---------------------------------------------------------------------------
-- Tier 3 + tier-2 fallback: add one pinned asset (version/os/arch explicit)
-- ---------------------------------------------------------------------------

local function add_pinned(vl, e, seen)
    local dedup = e[1] .. "|" .. e[4]
    if seen[dedup] then return end
    seen[dedup] = true
    vmrAddItem(vl, e[1], {
        url = DOWN_BASE .. "&fileName=" .. e[4] .. "&objectKey=" .. e[5],
        arch = e[3], os = e[2],
        installer = vmrInstallerUnarchiver,
        extra = "", sum = "", sum_type = "", size = 0, lts = "",
    })
end

-- ---------------------------------------------------------------------------
-- Tier 2: dynamic discovery of regular-named 1.x stable assets
--   `cangjie-sdk-<asset_os>-<asset_arch>-<version><ext>`
-- ---------------------------------------------------------------------------

local STABLE_TARGETS = {
    { "linux",   "amd64", "linux",   "x64" },
    { "linux",   "arm64", "linux",   "aarch64" },
    { "darwin",  "amd64", "mac",     "x64" },
    { "darwin",  "arm64", "mac",     "aarch64" },
    { "windows", "amd64", "windows", "x64" },
}

-- Skip non-desktop / variant assets.
local EXCLUDE = { "android", "ios", "ohos", "sanitizer", "stdx", "frontend", "vscode", "-beta" }

-- vmrGetResponse may return a string userdata (StringUD) on some vmr builds;
-- coerce with tostring() before any string.* call, and pcall to contain errors.
local function safe_get(url)
    local ok, resp = pcall(vmrGetResponse, url, 300, {})
    if not ok or resp == nil then
        return ""
    end
    resp = tostring(resp)
    if resp == "" then
        return ""
    end
    return resp
end

-- True if the response body is a GitCode rate-limit (429) error rather than a
-- releases array. GitCode answers an exceeded account with:
--   {"error_code":429,"error_message":"429 ... per hour ..."}
-- Left unhandled, this parses as an empty array and silently hides 1.3.0-alpha.
local function is_rate_limited(resp)
    return resp ~= "" and string.find(resp, '"error_code"%s*:%s*429', 1, false) ~= nil
end

-- vmr's Lua sandbox disables io.stderr and os.getenv, so diagnostics go to a
-- file and are toggled by the file's existence (touch /tmp/cangjie_diag to enable).
local DIAG_LOG = "/tmp/cangjie_nightly.log"
local function diag_enabled()
    local fh = io.open("/tmp/cangjie_diag", "r")
    if fh then fh:close() return true end
    return false
end
local function diag(msg)
    if not diag_enabled() then return end
    local fh = io.open(DIAG_LOG, "a")
    if fh then fh:write(msg .. "\n") fh:close() end
end

-- Warn to a log file (the sandbox has no io.stderr, and stdout carries the
-- version payload to vmr, so a log file is the only safe channel).
local function warn(msg)
    diag("warning: " .. msg)
end

-- GET with retry-on-429 and exponential backoff. GitCode throttles the shared
-- nightly_build API account intermittently (429), so a single attempt often
-- fails even when the channel is healthy. Returns the first non-429 body, or
-- the last 429 body once retries are exhausted (caller decides how to treat it).
--
-- CRITICAL: the returned value is the RAW vmrGetResponse result — possibly a
-- StringUD userdata — and MUST be handed to vmrInitGJson untouched. Calling
-- tostring() on it yields a pointer string ("StringUD: 0x..."), which parses as
-- an empty array and silently hides every nightly (1.3.0-alpha) release. The
-- 429 probe below stringifies only its own local copy for pattern matching.
local function safe_get_retry(url, max_attempts)
    max_attempts = max_attempts or 4
    local resp
    for attempt = 1, max_attempts do
        local ok, r = pcall(vmrGetResponse, url, 300, {})
        if ok and r ~= nil then resp = r end
        local s = tostring(resp or "")
        if not is_rate_limited(s) then
            return resp
        end
        if attempt < max_attempts then
            -- Back off: 2s, 4s, 8s ... capped, so a throttled window can clear.
            local delay = math.min(2 ^ attempt, 30)
            warn(string.format(
                "gitcode nightly API rate-limited (429) on page fetch, retry %d/%d in %ds",
                attempt, max_attempts - 1, delay))
            os.execute(string.format("sleep %d", delay))
        end
    end
    warn("gitcode nightly API still rate-limited (429) after "
        .. max_attempts .. " attempts; nightly (1.3.0-alpha) versions may be missing")
    return resp
end

-- Resolve the current hashed `version.<hash>.js` bundle URL from a download page.
-- The hash changes on every site rebuild, so it is discovered, never hardcoded.
local function resolve_version_js()
    local page = safe_get("https://cangjie-lang.cn/download/1.2.1")
    if page == "" then
        return ""
    end
    local js = string.match(page, "organization/download/(version%.[0-9a-f]+%.js)")
    if js == nil or js == "" then
        return ""
    end
    return CDN_BASE .. "organization/download/" .. js
end

-- Add one dynamically-discovered stable asset. Returns true if accepted.
-- Enforces the tier-2 version window so 1.3+ is never claimed here.
local function add_dynamic(vl, name, okey, seen)
    if not string.find(name, "cangjie-sdk-", 1, true) then
        return false
    end
    for _, bad in ipairs(EXCLUDE) do
        if string.find(name, bad, 1, true) then
            return false
        end
    end
    local ver = string.match(name, "cangjie%-sdk%-%w+%-%w+%-(%d[%d%.]*)")
    if ver then
        ver = string.gsub(ver, "%.$", "")
    end
    if not ver or ver == "" or not in_dynamic_range(ver) then
        return false
    end
    local os_name, arch
    for _, t in ipairs(STABLE_TARGETS) do
        if string.find(name, t[3], 1, true) and string.find(name, t[4], 1, true) then
            os_name, arch = t[1], t[2]
            break
        end
    end
    if not os_name then
        return false
    end
    local dedup = ver .. "|" .. name
    if seen[dedup] then
        return false
    end
    seen[dedup] = true
    vmrAddItem(vl, ver, {
        url = DOWN_BASE .. "&fileName=" .. name .. "&objectKey=" .. okey,
        arch = arch, os = os_name,
        installer = vmrInstallerUnarchiver,
        extra = "", sum = "", sum_type = "", size = 0, lts = "",
    })
    return true
end

function crawl_stable()
    local vl = vmrNewVersionList()
    local seen = {}

    -- Tier 2 (重点): live discovery, auto-follows new 1.0.x-1.2.x releases.
    local dynamic_count = 0
    local js_url = resolve_version_js()
    if js_url ~= "" then
        local resp = safe_get(js_url)
        if resp ~= "" then
            for name, okey in string.gmatch(resp, "fileName=([^&]+)&objectKey=([0-9a-fA-F]+)") do
                if add_dynamic(vl, name, okey, seen) then
                    dynamic_count = dynamic_count + 1
                end
            end
        end
    end

    -- Tier 3 (always): legacy 0.53.x from the static table.
    for _, e in ipairs(LEGACY) do
        add_pinned(vl, e, seen)
    end

    -- Tier 2 offline fallback: if live discovery found nothing, serve the known
    -- 1.0.x-1.2.x builds so the dynamic tier never regresses to empty.
    if dynamic_count == 0 then
        for _, e in ipairs(FALLBACK_1X) do
            add_pinned(vl, e, seen)
        end
    end

    return vl
end

-- ---------------------------------------------------------------------------
-- Tier 1: Nightly Builds (1.3.0-alpha and newer) from GitCode — kept as-is
-- ---------------------------------------------------------------------------

local API = "https://gitcode.com/api/v5/repos/Cangjie/nightly_build/releases"

-- Platform targets: {vmr_os, vmr_arch, asset_os, asset_arch, asset_ext}
local TARGETS = {
    { "linux",   "amd64", "linux",   "x64",     ".tar.gz" },
    { "linux",   "arm64", "linux",   "aarch64", ".tar.gz" },
    { "darwin",  "amd64", "mac",     "x64",     ".tar.gz" },
    { "darwin",  "arm64", "mac",     "aarch64", ".tar.gz" },
    { "windows", "amd64", "windows", "x64",     ".zip" },
}

-- GitCode API caps limit at 20/page; nightly_build has 30+ releases, so page
-- until an empty array. Safety cap of 10 pages (200 releases).
local MAX_PAGES = 10

function crawl_nightly()
    local vl = vmrNewVersionList()
    for page = 1, MAX_PAGES do
        local resp = safe_get_retry(API .. "?page=" .. page)
        diag("page=" .. page .. " is429=" .. tostring(is_rate_limited(tostring(resp))))
        if is_rate_limited(tostring(resp)) then
            -- Retries exhausted and still throttled: stop paging rather than
            -- mistaking the throttle for an empty last page. Whatever earlier
            -- pages yielded is kept, and warn() already told the user.
            break
        end
        local root = vmrInitGJson(resp)
        local found = false
        vmrSliceEach(root, "", function(_, release)
            found = true
            local tag = vmrGetString(release, "tag_name")
            if tag ~= "" then diag("  rel tag=" .. tag) end
            if tag == "" then return end
            vmrSliceEach(release, "assets", function(_, asset)
                local name = vmrGetString(asset, "name")
                local url2 = vmrGetString(asset, "browser_download_url")
                if name == "" or url2 == "" then return end
                for _, t in ipairs(TARGETS) do
                    local expected = "cangjie-sdk-" .. t[3] .. "-" .. t[4] .. "-" .. tag .. t[5]
                    if name == expected then
                        vmrAddItem(vl, tag, {
                            url = url2, arch = t[2], os = t[1],
                            installer = vmrInstallerUnarchiver,
                            extra = "", sum = "", sum_type = "", size = 0, lts = "",
                        })
                        return
                    end
                end
            end)
        end)
        if not found then break end
    end
    return vl
end

function crawl()
    return C.merge(crawl_stable(), crawl_nightly())
end
