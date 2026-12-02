--[[
    Cangjie programming language (华为仓颉) for VMR.

    Sources the nightly SDK builds published on GitCode:
      https://gitcode.com/Cangjie/nightly_build

    Each release is a Nightly Build tag like `1.3.0-alpha.20261103001050`.
    The SDK archives extract to a single top-level `cangjie/` directory holding
    `bin/` (cjc, cjc-frontend), `lib/`, `runtime/`, `modules/`, etc. The
    official `envsetup.sh` sets `CANGJIE_HOME` to that directory and prepends
    `$CANGJIE_HOME/bin` to PATH, which is what the installer config below
    mirrors. The compiler carries its own RPATH, so `LD_LIBRARY_PATH` is not
    required for `cjc` itself.
--]]

local C = dofile(__vmr_plugin_dir .. "/_vmr_common.lua")

-- global variables
sdk_name = "cangjie"
plugin_name = "cangjie"
plugin_version = "0.2"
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

function crawl()
    local vl = vmrNewVersionList()

    for page = 1, MAX_PAGES do
        local url = API .. "?page=" .. page
        local resp = vmrGetResponse(url, 300, {})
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
