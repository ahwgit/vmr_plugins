--[[
    Cangjie programming language (华为仓颉) for VMR.

    Sources THREE release channels:

      1. Nightly Builds — GitCode `Cangjie/nightly_build` (tags like
         `1.3.0-alpha.20261103001050`), crawled live from the GitCode API.
      2. STS + LTS stable builds (1.0.x / 1.1.x / 1.2.x …) — discovered live from
         the official download centre's JS bundle
         (`https://cangjie-lang.cn/download/<ver>` → `version.<hash>.js`).
      3. Legacy 0.53.x builds — served from a small static table, because their
         asset names (`Cangjie-<ver>-<os>_<arch>.tar.gz`) don't carry the version
         in a place a filename parser can recover it from.

    The stable + legacy channels are served by an anonymous, key-signed endpoint:
      https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267&fileName=<name>&objectKey=<key>

    Each SDK archive extracts to a single top-level `cangjie/` directory holding
    `bin/` (cjc, cjc-frontend), `lib/`, `runtime/`, `modules/`, `envsetup.sh`.
    The official `envsetup.sh` sets `CANGJIE_HOME` to that directory and prepends
    `$CANGJIE_HOME/bin` to PATH, which the installer config below mirrors. The
    compiler carries its own RPATH, so `LD_LIBRARY_PATH` is not required for `cjc`.
--]]

local C = dofile(__vmr_plugin_dir .. "/_vmr_common.lua")

-- global variables
sdk_name = "cangjie"
plugin_name = "cangjie"
plugin_version = "0.4"
homepage = "https://cangjie-lang.cn/"

-- installer config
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
-- Stable (STS/LTS) + legacy channels from the official download centre
-- ---------------------------------------------------------------------------

local DOWN_BASE = "https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267"
local CDN_BASE = "https://csdnimg.cn/release/devpress-cangjie/public/js/chunk/"

-- Legacy 0.53.x builds: { display_version, vmr_os, vmr_arch, fileName, objectKey }.
-- Their asset names don't carry the version where a parser can recover it, so we
-- pin the version/os/arch explicitly instead of deriving them from the filename.
local LEGACY = {
    { "0.53.13", "linux", "amd64", "Cangjie-0.53.13-linux_x64.tar.gz", "6719f1eb3af6947e3c6af327" },
    { "0.53.13", "linux", "arm64", "Cangjie-0.53.13-linux_aarch64.tar.gz", "6719f1ec3af6947e3c6af328" },
    { "0.53.13", "darwin", "amd64", "Cangjie-0.53.13-darwin_x64.tar.gz", "6719f1c13af6947e3c6af325" },
    { "0.53.13", "darwin", "arm64", "Cangjie-0.53.13-darwin_aarch64.tar.gz", "6719f1b33af6947e3c6af322" },
    { "0.53.13", "windows", "amd64", "Cangjie-0.53.13-windows_x64.zip", "6719f1e13af6947e3c6af326" },
    { "0.53.18", "linux", "amd64", "Cangjie-0.53.18-linux_x64.tar.gz", "67a2c8976a75297d1cdc1d4c" },
    { "0.53.18", "linux", "arm64", "Cangjie-0.53.18-linux_aarch64.tar.gz", "67a2c8606a75297d1cdc1d48" },
    { "0.53.18", "darwin", "amd64", "Cangjie-0.53.18-darwin_x64.tar.gz", "67a2c8976a75297d1cdc1d4d" },
    { "0.53.18", "darwin", "arm64", "Cangjie-0.53.18-darwin_aarch64.tar.gz", "67a2c88e6a75297d1cdc1d4b" },
    { "0.53.18", "windows", "amd64", "Cangjie-0.53.18-windows_x64.zip", "67a2c8a26a75297d1cdc1d4e" },
}

-- Platform targets for the regular-named stable assets:
-- `cangjie-sdk-<asset_os>-<asset_arch>-<version><ext>`
local STABLE_TARGETS = {
    { "linux",   "amd64", "linux",   "x64" },
    { "linux",   "arm64", "linux",   "aarch64" },
    { "darwin",  "amd64", "mac",     "x64" },
    { "darwin",  "arm64", "mac",     "aarch64" },
    { "windows", "amd64", "windows", "x64" },
}

-- Skip non-desktop / variant assets.
local EXCLUDE = { "android", "ios", "ohos", "sanitizer", "stdx", "frontend", "vscode", "-beta" }

-- Resolve the current hashed `version.<hash>.js` bundle URL from a download page.
-- The hash changes on every site rebuild, so it is discovered, never hardcoded.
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

-- Add one stable asset. `forced_ver` (legacy path) overrides filename parsing.
local function add_stable(vl, name, okey, seen, forced_ver)
    local ver = forced_ver and forced_ver.ver
    if not ver then
        ver = string.match(name, "cangjie%-sdk%-%w+%-%w+%-(%d[%d%.]*)")
        if ver then
            ver = string.gsub(ver, "%.$", "")
        end
    end
    if not ver or ver == "" then
        return false
    end
    -- dedupe on version+name: the same asset file name recurs across versions,
    -- so keying by name alone would wrongly drop every later version.
    local dedup = ver .. "|" .. name
    if seen[dedup] then
        return false
    end
    local os_name, arch
    if forced_ver then
        os_name, arch = forced_ver.os, forced_ver.arch
    else
        if not string.find(name, "cangjie-sdk-", 1, true) then
            return false
        end
        for _, bad in ipairs(EXCLUDE) do
            if string.find(name, bad, 1, true) then
                return false
            end
        end
        for _, t in ipairs(STABLE_TARGETS) do
            if string.find(name, t[3], 1, true) and string.find(name, t[4], 1, true) then
                os_name, arch = t[1], t[2]
                break
            end
        end
    end
    if not os_name then
        return false
    end
    seen[dedup] = true
    vmrAddItem(vl, ver, {
        url = DOWN_BASE .. "&fileName=" .. name .. "&objectKey=" .. okey,
        arch = arch,
        os = os_name,
        installer = vmrInstallerUnarchiver,
        extra = "",
        sum = "",
        sum_type = "",
        size = 0,
        lts = "",
    })
    return true
end

function crawl_stable()
    local vl = vmrNewVersionList()
    local seen = {}
    local count = 0

    -- Live discovery of regular-named STS/LTS builds (auto-follows new releases).
    local js_url = resolve_version_js()
    if js_url ~= "" then
        local resp = safe_get(js_url)
        if resp ~= "" then
            for name, okey in string.gmatch(resp, "fileName=([^&]+)&objectKey=([0-9a-fA-F]+)") do
                if add_stable(vl, name, okey, seen, nil) then
                    count = count + 1
                end
            end
        end
    end

    -- Legacy 0.53.x fallback: their names defeat filename parsing, so serve them
    -- from the pinned table whenever live discovery is unavailable or incomplete.
    for _, e in ipairs(LEGACY) do
        add_stable(vl, e[4], e[5], seen, { ver = e[1], os = e[2], arch = e[3] })
    end

    return vl
end

-- ---------------------------------------------------------------------------
-- Nightly Builds from GitCode
-- ---------------------------------------------------------------------------

local API = "https://gitcode.com/api/v5/repos/Cangjie/nightly_build/releases"

-- Platform targets: {vmr_os, vmr_arch, asset_os, asset_arch, asset_ext}
local TARGETS = {
    { "linux",  "amd64", "linux",   "x64",     ".tar.gz" },
    { "linux",  "arm64", "linux",   "aarch64", ".tar.gz" },
    { "darwin", "amd64", "mac",     "x64",     ".tar.gz" },
    { "darwin", "arm64", "mac",     "aarch64", ".tar.gz" },
    { "windows","amd64", "windows", "x64",     ".zip" },
}

-- Exact asset name for a target: `cangjie-sdk-<os>-<arch>-<version><ext>`.
-- Exact matching keeps `-android`, `-ohos`, `-sanitizer` and `stdx`/`frontend`
-- assets from being picked up.
--
-- Pagination: GitCode API caps limit at 20 per page. The nightly_build repo
-- has 30+ releases, so we must loop through pages until an empty array is
-- returned. Safety limit of 10 pages (200 releases) prevents infinite loops.
local MAX_PAGES = 10

function crawl_nightly()
    local vl = vmrNewVersionList()

    for page = 1, MAX_PAGES do
        local url = API .. "?page=" .. page
        local resp = safe_get(url)
        local root = vmrInitGJson(resp)

        local found = false
        vmrSliceEach(root, "", function(_, release)
            found = true
            local tag = vmrGetString(release, "tag_name")
            if tag == "" then
                return
            end

            vmrSliceEach(release, "assets", function(_, asset)
                local name = vmrGetString(asset, "name")
                if name == "" then
                    return
                end
                local url2 = vmrGetString(asset, "browser_download_url")
                if url2 == "" then
                    return
                end

                for _, t in ipairs(TARGETS) do
                    local expected = "cangjie-sdk-" .. t[3] .. "-" .. t[4] .. "-" .. tag .. t[5]
                    if name == expected then
                        vmrAddItem(vl, tag, {
                            url = url2,
                            arch = t[2],
                            os = t[1],
                            installer = vmrInstallerUnarchiver,
                            extra = "",
                            sum = "",
                            sum_type = "",
                            size = 0,
                            lts = "",
                        })
                        return
                    end
                end
            end)
        end)

        if not found then
            break
        end
    end

    return vl
end

function crawl()
    return C.merge(crawl_stable(), crawl_nightly())
end
