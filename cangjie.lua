--[[
    Cangjie programming language (华为仓颉) for VMR.

    Hybrid three-tier version discovery (targets vmr 0.8.7+):

      Tier 1  nightly  1.3.0-alpha+   GitCode Cangjie/nightly_build  (live, paginated)
      Tier 2  stable   1.0.0+         official download centre CDN   (dynamic discovery)
      Tier 3  legacy   0.53.x         signed download endpoint       (static table)

    Tier 2 auto-follows every new *stable* 1.x release (the hashed
    `version.<hash>.js` bundle URL is discovered from the download page, never
    hardcoded). Prereleases (-alpha/-beta/-rc) are left to the nightly channel.
    The static tables double as an offline fallback: if the CDN is unreachable,
    known 1.0.x-1.2.x builds are still served, so `vmr install cangjie` never
    regresses to an empty list.

    Requires vmr 0.8.7+:
      * `vmrGetResponseEx(url, ...) -> body, status`  (plain-string body + HTTP
        status, used for reliable HTTP-429 detection and retry)
      * `vmrPrint(format, ...)`                       (stderr diagnostics)
      * `tostring()` on a `vmrGetResponse` body yields the real body (`__tostring`)
--]]

local C = dofile(__vmr_plugin_dir .. "/_vmr_common.lua")

-- global variables
sdk_name = "cangjie"
plugin_name = "cangjie"
plugin_version = "0.8"
homepage = "https://cangjie-lang.cn/"

-- installer config
--
-- flag_files: locate the `cangjie/` directory inside the extracted archive
-- (the archive always extracts into that single top-level directory, and only
-- that directory contains `bin/`).
--
-- binary_dirs: expose `<install>/bin` on PATH so `cjc` is directly callable.
--
-- additional_envs: mirror envsetup.sh's `CANGJIE_HOME=<sdk root>`.
ic = C.installer({
    flag_files = {
        windows = { "bin" },
        darwin = { "bin" },
        linux = { "bin" },
    },
    binary_dirs = {
        windows = { { "bin" } },
        darwin = { { "bin" } },
        linux = { { "bin" } },
    },
    additional_envs = {
        { name = "CANGJIE_HOME", value = {} },
    },
})

-- ---------------------------------------------------------------------------
-- Diagnostics
--
-- vmr 0.8.7 added `vmrPrint`, which writes to stderr (never stdout), so it does
-- not corrupt vmr's version payload or the MCP stdio stream. Use it when
-- available; degrade to a silent no-op on older hosts rather than hand-rolling
-- a file logger that is off by default.
-- ---------------------------------------------------------------------------

local log
if type(vmrPrint) == "function" then
    log = function(fmt, ...)
        local ok, msg = pcall(string.format, fmt, ...)
        if not ok then msg = fmt end
        pcall(vmrPrint, "%s", msg)
    end
else
    log = function() end
end

-- ---------------------------------------------------------------------------
-- Tier 2 (dynamic) + Tier 3 (static) download endpoint
-- ---------------------------------------------------------------------------

local DOWN_BASE = "https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267"
local DOWN_PAGE = "https://cangjie-lang.cn/download"
local CDN_BASE  = "https://csdnimg.cn/release/devpress-cangjie/public/js/chunk/"

-- ---------------------------------------------------------------------------
-- Version helpers
-- ---------------------------------------------------------------------------

-- Split "1.2.1" -> { 1, 2, 1 } (numeric segments only; a prerelease suffix like
-- "1.3.0-alpha" -> { 1, 3, 0 }).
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

-- Pre-release tokens are served by the nightly channel, never by the stable
-- dynamic tier. Filtering tokens (instead of a hard version ceiling) means a
-- future stable 1.3.0 is picked up automatically once it ships.
local PRERELEASE = { "-alpha", "-beta", "-rc" }

-- Tier-2 membership: a *stable* (non-prerelease) build at or above 1.0.0.
-- 0.53.x is served by the static legacy table; prereleases go to nightly.
local function is_stable_1x(v)
    if ver_cmp(v, "1.0.0") < 0 then return false end
    for _, tok in ipairs(PRERELEASE) do
        if string.find(v, tok, 1, true) then return false end
    end
    return true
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

-- Skip non-desktop / variant assets. Only .zip / .tar.gz are accepted; the
-- Windows .exe is an installer binary and must not be added via the unarchiver.
local EXCLUDE = { "android", "ios", "ohos", "sanitizer", "stdx", "frontend", "vscode" }

local function is_accepted_ext(name)
    return string.find(name, ".tar.gz", 1, true) ~= nil
        or string.find(name, ".zip", 1, true) ~= nil
end

-- ---------------------------------------------------------------------------
-- Tier 3 legacy 0.53.x (static): { display_version, vmr_os, vmr_arch,
-- fileName, objectKey }. Irregular names defeat filename parsing -> pin
-- explicitly.
-- ---------------------------------------------------------------------------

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

-- Offline fallback for tier 2 (stable 1.0.x-1.2.x), used only when live
-- discovery yields nothing. Same shape as LEGACY. Windows .exe rows are
-- intentionally omitted (installer binary, not an archive).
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
    { "1.0.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.3.zip",         "68e725043115f673ef1280fa" },
    { "1.0.4", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.4.tar.gz",        "691154b9a1061e7e7ef142dd" },
    { "1.0.4", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.4.tar.gz",    "691155b0a1061e7e7ef142e0" },
    { "1.0.4", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.4.tar.gz",      "6911551ca1061e7e7ef142df" },
    { "1.0.4", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.4.zip",         "691154c8a1061e7e7ef142de" },
    { "1.0.5", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.5.tar.gz",        "698acf46bd66ae22b62330b0" },
    { "1.0.5", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.5.tar.gz",    "698acfa3bd66ae22b62330b1" },
    { "1.0.5", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.5.tar.gz",      "698acea5bd66ae22b62330ae" },
    { "1.0.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.5.zip",         "698acebfbd66ae22b62330af" },
    { "1.0.6", "linux",   "amd64", "cangjie-sdk-linux-x64-1.0.6.tar.gz",        "6afec29905b3c57676e0280e" },
    { "1.0.6", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.0.6.tar.gz",    "6afec29a05b3c57676e0280f" },
    { "1.0.6", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.0.6.tar.gz",      "6afec28305b3c57676e0280d" },
    { "1.0.6", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.6.zip",         "6afec29b05b3c57676e02810" },
    { "1.1.0", "linux",   "amd64", "cangjie-sdk-linux-x64-1.1.0.tar.gz",        "69e9d50c21f5a8178d6fd219" },
    { "1.1.0", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.1.0.tar.gz",      "69e9d37021f5a8178d6fd216" },
    { "1.1.0", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.1.0.tar.gz",      "69eac73121f5a8178d6fd21b" },
    { "1.1.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.0.zip",         "69e9d12b21f5a8178d6fd213" },
    { "1.1.3", "linux",   "amd64", "cangjie-sdk-linux-x64-1.1.3.tar.gz",        "6a19349d21f5a8178d6fd22b" },
    { "1.1.3", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.1.3.tar.gz",    "6a19350321f5a8178d6fd22c" },
    { "1.1.3", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.1.3.tar.gz",      "6a19312721f5a8178d6fd225" },
    { "1.1.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.3.zip",         "6a192b2521f5a8178d6fd222" },
    { "1.1.5", "linux",   "amd64", "cangjie-sdk-linux-x64-1.1.5.tar.gz",        "6af2e977e4bd101f57762f70" },
    { "1.1.5", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.1.5.tar.gz",    "6af2e781e4bd101f57762f6d" },
    { "1.1.5", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.1.5.tar.gz",      "6af2e393e4bd101f57762f68" },
    { "1.1.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.5.zip",         "6af2e042e4bd101f57762f65" },
    { "1.2.0", "linux",   "amd64", "cangjie-sdk-linux-x64-1.2.0.tar.gz",        "6ab1e26eece1f87ff5befa73" },
    { "1.2.0", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.2.0.tar.gz",    "6ab1e26eece1f87ff5befa72" },
    { "1.2.0", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.2.0.tar.gz",      "6ab1e6451320215435b23d52" },
    { "1.2.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.0.zip",         "6ab1eafae4bd101f57762f5e" },
    { "1.2.1", "linux",   "amd64", "cangjie-sdk-linux-x64-1.2.1.tar.gz",        "6af2edbae4bd101f57762f7c" },
    { "1.2.1", "linux",   "arm64", "cangjie-sdk-linux-aarch64-1.2.1.tar.gz",    "6af2edbbe4bd101f57762f7d" },
    { "1.2.1", "darwin",  "arm64", "cangjie-sdk-mac-aarch64-1.2.1.tar.gz",      "6af2ec43e4bd101f57762f78" },
    { "1.2.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.1.zip",         "6af2eb3ce4bd101f57762f75" },
}

-- ---------------------------------------------------------------------------
-- Shared: add one pinned asset (version/os/arch explicit)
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

-- Add one dynamically-discovered stable asset. Returns true if accepted.
local function add_dynamic(vl, name, okey, seen)
    if not string.find(name, "cangjie-sdk-", 1, true) then
        return false
    end
    for _, bad in ipairs(EXCLUDE) do
        if string.find(name, bad, 1, true) then
            return false
        end
    end
    -- Only archives: reject the Windows .exe installer binary.
    if not is_accepted_ext(name) then
        return false
    end
    local ver = string.match(name, "cangjie%-sdk%-%w+%-%w+%-(%d[%d%.]*)")
    if ver then
        ver = string.gsub(ver, "%.$", "")
    end
    if not ver or ver == "" or not is_stable_1x(ver) then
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

-- ---------------------------------------------------------------------------
-- HTTP helpers
-- ---------------------------------------------------------------------------

-- GET a URL and return the response body as a plain Lua string plus the HTTP
-- status. Uses `vmrGetResponseEx` (vmr 0.8.7+) which returns the body for any
-- status code, enabling reliable HTTP-429 detection. Returns "", 0 on error.
local function http_get(url, timeout)
    local ok, body, status = pcall(vmrGetResponseEx, url, timeout or 20, {})
    if not ok then
        return "", 0
    end
    return body or "", status or 0
end

-- True if the response is a GitCode rate-limit (429) rather than a releases
-- array. GitCode may answer a throttled account either with a real HTTP 429 or
-- with a 200 + error JSON body, so both are checked.
local function is_rate_limited(status, body)
    if status == 429 then return true end
    return body ~= "" and string.find(body, '"error_code"%s*:%s*429', 1, false) ~= nil
end

-- GET the nightly API with retry-on-429 and a bounded exponential backoff.
-- The shared nightly_build account is throttled intermittently, so a single
-- attempt often fails even when the channel is healthy. Returns body, status.
--
-- Backoff is capped at 5s total (2s + 3s) so a throttled window never stalls a
-- search. `os.execute("sleep")` is a no-op on Windows but that only skips the
-- wait; correctness is unaffected.
local function get_with_retry(url, max_attempts)
    max_attempts = max_attempts or 3
    local body, status = "", 0
    for attempt = 1, max_attempts do
        body, status = http_get(url, 20)
        if not is_rate_limited(status, body) then
            return body, status
        end
        if attempt < max_attempts then
            local delay = math.min(attempt * 2, 3)
            log("nightly API rate-limited (429), retry %d/%d in %ds",
                attempt, max_attempts - 1, delay)
            pcall(os.execute, string.format("sleep %d", delay))
        end
    end
    log("nightly API still rate-limited (429) after %d attempts; "
        .. "nightly (1.3.0-alpha) versions may be missing", max_attempts)
    return body, status
end

-- Resolve the current hashed `version.<hash>.js` bundle URL from the download
-- page. The hash changes on every site rebuild, so it is discovered, never
-- hardcoded. The URL lives in a `<script src="...">` attribute, not in the
-- visible page text, so CSS selection is preferred with a raw HTML match as a
-- fallback.
local function resolve_version_js()
    local body, status = http_get(DOWN_PAGE, 15)
    if status ~= 200 or body == "" then
        log("resolve_version_js: download page fetch failed (status=%d)", status)
        return ""
    end

    local js = ""
    -- Preferred: read the chunk URL from the script tag's src attribute.
    pcall(function()
        vmrEach(vmrInitSelection(body, "script"), function(_, s)
            if js ~= "" then return end
            local u = tostring(vmrAttr(s, "src") or "")
            if string.find(u, "organization/download/version", 1, true) then
                js = u
            end
        end)
    end)

    -- Fallback: match the bundle path directly in the raw HTML.
    if js == "" then
        local rel = string.match(body, "organization/download/(version%.[0-9a-f]+%.js)")
        if rel then js = "organization/download/" .. rel end
    end

    if js == "" then
        log("resolve_version_js: chunk bundle URL not found")
        return ""
    end
    return CDN_BASE .. js
end

-- ---------------------------------------------------------------------------
-- Tier 2 + Tier 3: stable channels
-- ---------------------------------------------------------------------------

function crawl_stable()
    local vl = vmrNewVersionList()
    local seen = {}

    -- Tier 2 (重点): live discovery, auto-follows every new stable 1.x release.
    local dynamic_count = 0
    local js_url = resolve_version_js()
    if js_url ~= "" then
        local body = http_get(js_url, 20)
        if body ~= "" then
            -- The bundle is HTML-escaped; the fileName/objectKey pairs survive
            -- a lossy HTML parse (all assets are present in practice).
            for name, okey in string.gmatch(body, "fileName=([^&]+)&objectKey=([0-9a-fA-F]+)") do
                if add_dynamic(vl, name, okey, seen) then
                    dynamic_count = dynamic_count + 1
                end
            end
        end
    end
    log("stable: dynamic discovery found %d assets", dynamic_count)

    -- Tier 3 (always): legacy 0.53.x from the static table.
    for _, e in ipairs(LEGACY) do
        add_pinned(vl, e, seen)
    end

    -- Tier 2 offline fallback: if live discovery found nothing, serve the known
    -- stable 1.0.x-1.2.x builds so the channel never regresses to empty.
    if dynamic_count == 0 then
        log("stable: dynamic tier empty, serving offline fallback table")
        for _, e in ipairs(FALLBACK_1X) do
            add_pinned(vl, e, seen)
        end
    end

    return vl
end

-- ---------------------------------------------------------------------------
-- Tier 1: Nightly Builds (1.3.0-alpha and newer) from GitCode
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
        local body, status = get_with_retry(API .. "?page=" .. page)
        if is_rate_limited(status, body) then
            -- Retries exhausted and still throttled: stop paging rather than
            -- mistaking the throttle for an empty last page. Whatever earlier
            -- pages yielded is kept, and log() already told the user.
            break
        end
        if body == "" then
            break
        end
        local root = vmrInitGJson(body)
        local found = false
        vmrSliceEach(root, "", function(_, release)
            found = true
            local tag = vmrGetString(release, "tag_name")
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
