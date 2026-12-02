--[[
    Cangjie programming language (华为仓颉) for VMR.
    PURE-STATIC channel list: legacy 0.53.x + LTS (1.0.x) + STS (1.1.x/1.2.x),
    merged with Nightly Builds from GitCode.

    All stable SDK (version, os, arch, fileName, objectKey) rows are embedded
    below, captured from the official download centre's JS bundle. Stable builds
    are served by an anonymous, key-signed endpoint:
      https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267&fileName=<name>&objectKey=<key>
    Nightly Builds come from:
      https://gitcode.com/Cangjie/nightly_build

    SDK archives extract to a single top-level `cangjie/` directory holding
    `bin/`, `lib/`, `runtime/`, `modules/`, `envsetup.sh`. The installer config
    below mirrors envsetup.sh (CANGJIE_HOME + PATH).
--]]

local C = dofile(__vmr_plugin_dir .. "/_vmr_common.lua")

sdk_name = "cangjie"
plugin_name = "cangjie"
plugin_version = "0.4"
homepage = "https://cangjie-lang.cn/"

ic = C.installer({
    flag_files    = { windows = { "bin" }, darwin = { "bin" }, linux = { "bin" } },
    binary_dirs   = { windows = { { "bin" } }, darwin = { { "bin" } }, linux = { { "bin" } } },
    additional_envs = { { name = "CANGJIE_HOME", value = {} } },
})

local DOWN_BASE = "https://cangjie-lang.cn/v1/files/auth/downLoad?nsId=142267"

-- Every stable build: { display_version, vmr_os, vmr_arch, asset_file_name, objectKey }.
-- Version and os/arch are explicit (decoupled from the file name), so irregular
-- legacy names (Cangjie-<ver>-<os>_<arch>) are covered without any parsing.
-- Zero network needed for the stable channel -> works on any vmr/network.
FALLBACK_STABLE = {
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
    { "1.0.0", "linux", "amd64", "cangjie-sdk-linux-x64-1.0.0.tar.gz", "68637fc53bcda926055851db" },
    { "1.0.0", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.0.0.tar.gz", "68637e793bcda926055851da" },
    { "1.0.0", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.0.0.tar.gz", "68637e5c3bcda926055851d9" },
    { "1.0.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.0.zip", "6863801f3bcda926055851dc" },
    { "1.0.1", "linux", "amd64", "cangjie-sdk-linux-x64-1.0.1.tar.gz", "68a67996d1b22272d50f15f2" },
    { "1.0.1", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.0.1.tar.gz", "68a67947d1b22272d50f15f1" },
    { "1.0.1", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.0.1.tar.gz", "68a677f8d1b22272d50f15ed" },
    { "1.0.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.1.zip", "68a6780fd1b22272d50f15ee" },
    { "1.0.3", "linux", "amd64", "cangjie-sdk-linux-x64-1.0.3.tar.gz", "68e725c23115f673ef1280fc" },
    { "1.0.3", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.0.3.tar.gz", "68e7251a3115f673ef1280fb" },
    { "1.0.3", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.0.3.tar.gz", "68e724fb3115f673ef1280f9" },
    { "1.0.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.3.exe", "68e724d33115f673ef1280f8" },
    { "1.0.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.3.zip", "68e725043115f673ef1280fa" },
    { "1.0.4", "linux", "amd64", "cangjie-sdk-linux-x64-1.0.4.tar.gz", "691154b9a1061e7e7ef142dd" },
    { "1.0.4", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.0.4.tar.gz", "691155b0a1061e7e7ef142e0" },
    { "1.0.4", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.0.4.tar.gz", "6911551ca1061e7e7ef142df" },
    { "1.0.4", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.4.exe", "691154a3a1061e7e7ef142dc" },
    { "1.0.4", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.4.zip", "691154c8a1061e7e7ef142de" },
    { "1.0.5", "linux", "amd64", "cangjie-sdk-linux-x64-1.0.5.tar.gz", "698acf46bd66ae22b62330b0" },
    { "1.0.5", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.0.5.tar.gz", "698acfa3bd66ae22b62330b1" },
    { "1.0.5", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.0.5.tar.gz", "698acea5bd66ae22b62330ae" },
    { "1.0.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.5.exe", "698ace98bd66ae22b62330ad" },
    { "1.0.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.5.zip", "698acebfbd66ae22b62330af" },
    { "1.0.6", "linux", "amd64", "cangjie-sdk-linux-x64-1.0.6.tar.gz", "6afec29905b3c57676e0280e" },
    { "1.0.6", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.0.6.tar.gz", "6afec29a05b3c57676e0280f" },
    { "1.0.6", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.0.6.tar.gz", "6afec28305b3c57676e0280d" },
    { "1.0.6", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.6.exe", "6afec27605b3c57676e0280c" },
    { "1.0.6", "windows", "amd64", "cangjie-sdk-windows-x64-1.0.6.zip", "6afec29b05b3c57676e02810" },
    { "1.1.0", "linux", "amd64", "cangjie-sdk-linux-x64-1.1.0.tar.gz", "69e9d50c21f5a8178d6fd219" },
    { "1.1.0", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.1.0.tar.gz", "69e9d37021f5a8178d6fd216" },
    { "1.1.0", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.1.0.tar.gz", "69eac73121f5a8178d6fd21b" },
    { "1.1.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.0.exe", "69e9d10221f5a8178d6fd210" },
    { "1.1.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.0.zip", "69e9d12b21f5a8178d6fd213" },
    { "1.1.3", "linux", "amd64", "cangjie-sdk-linux-x64-1.1.3.tar.gz", "6a19349d21f5a8178d6fd22b" },
    { "1.1.3", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.1.3.tar.gz", "6a19350321f5a8178d6fd22c" },
    { "1.1.3", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.1.3.tar.gz", "6a19312721f5a8178d6fd225" },
    { "1.1.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.3.exe", "6a192ae321f5a8178d6fd21f" },
    { "1.1.3", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.3.zip", "6a192b2521f5a8178d6fd222" },
    { "1.1.5", "linux", "amd64", "cangjie-sdk-linux-x64-1.1.5.tar.gz", "6af2e977e4bd101f57762f70" },
    { "1.1.5", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.1.5.tar.gz", "6af2e781e4bd101f57762f6d" },
    { "1.1.5", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.1.5.tar.gz", "6af2e393e4bd101f57762f68" },
    { "1.1.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.5.exe", "6af2e010e4bd101f57762f62" },
    { "1.1.5", "windows", "amd64", "cangjie-sdk-windows-x64-1.1.5.zip", "6af2e042e4bd101f57762f65" },
    { "1.2.0", "linux", "amd64", "cangjie-sdk-linux-x64-1.2.0.tar.gz", "6ab1e26eece1f87ff5befa73" },
    { "1.2.0", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.2.0.tar.gz", "6ab1e26eece1f87ff5befa72" },
    { "1.2.0", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.2.0.tar.gz", "6ab1e6451320215435b23d52" },
    { "1.2.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.0.exe", "6ab1eab0e4bd101f57762f5b" },
    { "1.2.0", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.0.zip", "6ab1eafae4bd101f57762f5e" },
    { "1.2.1", "linux", "amd64", "cangjie-sdk-linux-x64-1.2.1.tar.gz", "6af2edbae4bd101f57762f7c" },
    { "1.2.1", "linux", "arm64", "cangjie-sdk-linux-aarch64-1.2.1.tar.gz", "6af2edbbe4bd101f57762f7d" },
    { "1.2.1", "darwin", "arm64", "cangjie-sdk-mac-aarch64-1.2.1.tar.gz", "6af2ec43e4bd101f57762f78" },
    { "1.2.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.1.exe", "6af2ea90e4bd101f57762f72" },
    { "1.2.1", "windows", "amd64", "cangjie-sdk-windows-x64-1.2.1.zip", "6af2eb3ce4bd101f57762f75" },
}

local function add_stable(vl, ver, os_name, arch, name, okey, seen)
    if not ver or ver == "" then return end
    local dedup = ver .. "|" .. name
    if seen[dedup] then return end
    seen[dedup] = true
    vmrAddItem(vl, ver, {
        url = DOWN_BASE .. "&fileName=" .. name .. "&objectKey=" .. okey,
        arch = arch, os = os_name,
        installer = vmrInstallerUnarchiver,
        extra = "", sum = "", sum_type = "", size = 0, lts = "",
    })
end

function crawl_stable()
    local vl = vmrNewVersionList()
    local seen = {}
    for _, e in ipairs(FALLBACK_STABLE) do
        add_stable(vl, e[1], e[2], e[3], e[4], e[5], seen)
    end
    return vl
end

local API = "https://gitcode.com/api/v5/repos/Cangjie/nightly_build/releases"

local NIGHTLY_TARGETS = {
    { "linux",   "amd64", "linux",   "x64",     ".tar.gz" },
    { "linux",   "arm64", "linux",   "aarch64", ".tar.gz" },
    { "darwin",  "amd64", "mac",     "x64",     ".tar.gz" },
    { "darwin",  "arm64", "mac",     "aarch64", ".tar.gz" },
    { "windows", "amd64", "windows", "x64",     ".zip" },
}
local MAX_PAGES = 10

function crawl_nightly()
    local vl = vmrNewVersionList()
    for page = 1, MAX_PAGES do
        local resp = vmrGetResponse(API .. "?page=" .. page, 300, {})
        local root = vmrInitGJson(resp)
        local found = false
        vmrSliceEach(root, "", function(_, release)
            found = true
            local tag = vmrGetString(release, "tag_name")
            if tag == "" then return end
            vmrSliceEach(release, "assets", function(_, asset)
                local name = vmrGetString(asset, "name")
                local url2 = vmrGetString(asset, "browser_download_url")
                if name == "" or url2 == "" then return end
                for _, t in ipairs(NIGHTLY_TARGETS) do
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
