--[[
    Offline cache regression tests for jumpskip.lua.

    Runs the real script against a mocked mpv API and a mocked curl, so the
    complete file-loaded -> cache -> provider pipeline is exercised.

    Usage: lua5.4 tests/offline_cache_test.lua
--]]

local cjson = require 'cjson'

local ROOT = (arg[0] or ''):match('^(.*)/tests/[^/]+$') or '.'
local SCRIPT = ROOT .. '/jumpskip.lua'
local DURATION = 1420
local FILENAME = 'Test.Show.S01E02.1080p.mkv'
local PATH = '/videos/' .. FILENAME

local function log(...)
    if not os.getenv('QUIET') then io.write(string.format(...), '\n') end
end

local function fail(message)
    io.stderr:write('FAIL: ' .. message .. '\n')
    os.exit(1)
end

local function assert_true(value, message)
    if not value then fail(message) end
end

local function shell_quote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function mkdir(path)
    os.execute('mkdir -p ' .. shell_quote(path))
end

local function tmpdir()
    local handle = assert(io.popen('mktemp -d'))
    local path = handle:read('*l')
    handle:close()
    return path
end

local function list_files(dir)
    local handle = io.popen('ls -1 ' .. shell_quote(dir) .. ' 2>/dev/null')
    local files = {}
    if handle then
        for line in handle:lines() do files[#files + 1] = line end
        handle:close()
    end
    return files
end

local function read_file(path)
    local handle = io.open(path, 'r')
    if not handle then return nil end
    local data = handle:read('*a')
    handle:close()
    return data
end

local function write_file(path, data)
    local handle = assert(io.open(path, 'w'))
    handle:write(data)
    handle:close()
end

-- ---------------------------------------------------------------------------
-- mpv mock
-- ---------------------------------------------------------------------------
local mock

local function reset_mock(run_dir, network)
    mock = {
        run_dir = run_dir,
        network = network or function() return {status = 0, stdout = '404', body = ''} end,
        events = {},
        messages = {},
        set_native = {},
        commands = {},
        requests = {},
        timers = {},
        playlist = {},
    }

    local function join(a, b)
        if not a or a == '' then return b end
        if a:sub(-1) == '/' then return a .. b end
        return a .. '/' .. b
    end

    local mp = {
        msg = {
            info = function(msg, ...) log('[info] ' .. string.format(msg, ...)) end,
            warn = function(msg, ...) log('[warn] ' .. string.format(msg, ...)) end,
            error = function(msg, ...) log('[error] ' .. string.format(msg, ...)) end,
            verbose = function() end,
            fatal = function() end,
        },
        get_property = function(name)
            if name == 'path' then return PATH end
            if name == 'filename' then return FILENAME end
            if name == 'media-title' then return FILENAME end
            if name == 'working-directory' then return '/videos' end
            return nil
        end,
        get_property_number = function(name)
            if name == 'duration' then return DURATION end
            if name == 'time-pos' then return 1 end
            if name == 'playlist-pos' then return 0 end
            return nil
        end,
        get_property_native = function(name)
            if name == 'metadata' then return {imdb_id = 'tt1234567'} end
            if name == 'chapter-list' then return {} end
            if name == 'playlist' then return mock.playlist end
            return mock.properties and mock.properties[name] or nil
        end,
        set_property_native = function(name, value)
            mock.set_native[name] = cjson.decode(cjson.encode(value))
            return nil
        end,
        observe_property = function() end,
        register_event = function(name, callback) mock.events[name] = callback end,
        register_script_message = function(name, callback) mock.messages[name] = callback end,
        add_timeout = function(_, callback)
            local entry = {callback = callback, alive = true}
            mock.timers[#mock.timers + 1] = entry
            return {kill = function() entry.alive = false end}
        end,
        add_periodic_timer = function() return {kill = function() end} end,
        add_key_binding = function() return {kill = function() end} end,
        add_forced_key_binding = function() return {kill = function() end} end,
        remove_key_binding = function() end,
        commandv = function(...) mock.commands[#mock.commands + 1] = {...} end,
        command_native = function() return {status = 0} end,
        abort_async_command = function() end,
        osd_message = function() end,
        get_time = function() return 0 end,
        create_osd_overlay = function()
            return {
                data = '', res_x = 0, res_y = 0, z = 0,
                update = function(self) mock.overlay = self end,
                remove = function() end,
            }
        end,
        command_native_async = function(spec, callback)
            local args = spec.args or {}
            local output, url
            for index, value in ipairs(args) do
                if value == '-o' then output = args[index + 1] end
                url = value
            end
            mock.requests[#mock.requests + 1] = url
            local response = mock.network(url)
            if output then write_file(output, response.body or '') end
            callback(true, {status = response.status or 0, stdout = response.stdout or '200',
                stderr = response.stderr or ''}, nil)
            return #mock.requests
        end,
    }

    function mock.run_timers()
        local steps = 0
        while steps < 1000 do
            local entry
            for index, candidate in ipairs(mock.timers) do
                if candidate.alive then entry = candidate table.remove(mock.timers, index) break end
            end
            if not entry then return end
            steps = steps + 1
            entry.alive = false
            entry.callback()
        end
        fail('timer loop did not settle')
    end

    local utils = {
        format_json = function(value) return cjson.encode(value) end,
        parse_json = function(text)
            local ok, value = pcall(cjson.decode, text)
            if not ok then return nil, tostring(value) end
            return value
        end,
        join_path = join,
        getcwd = function() return run_dir end,
        get_user_path = function(path)
            if path:sub(1, 2) == '~~' then return run_dir .. path:sub(3) end
            return path
        end,
        readdir = function(dir)
            local handle = io.popen('test -d ' .. shell_quote(dir) .. ' && ls -1 ' .. shell_quote(dir))
            if not handle then return nil end
            local files, any = {}, false
            for line in handle:lines() do files[#files + 1] = line any = true end
            local ok = handle:close()
            if not any and not ok then return nil end
            return files
        end,
    }

    local options = {read_options = function() end}

    local assdraw = {
        ass_new = function()
            local ass = {text = ''}
            local methods = {'new_event', 'append', 'draw_start', 'draw_stop', 'pos',
                'rect_cw', 'round_rect_cw'}
            for _, name in ipairs(methods) do ass[name] = function() end end
            return ass
        end,
    }

    package.loaded['mp'] = mp
    package.loaded['mp.utils'] = utils
    package.loaded['mp.options'] = options
    package.loaded['mp.assdraw'] = assdraw
    package.preload['mp'] = function() return mp end
    package.preload['mp.utils'] = function() return utils end
    package.preload['mp.options'] = function() return options end
    package.preload['mp.assdraw'] = function() return assdraw end
    return mock
end

local function write_config(run_dir, options)
    local lines = {
        'enabled=yes',
        'cache_enabled=yes',
        'cache_dir=' .. run_dir .. '/cache',
        'cache_offline_only=' .. (options.offline and 'yes' or 'no'),
        'cache_ttl_days=' .. tostring(options.ttl or 30),
        'provider_priority_tvshow=introdb',
        'mark_chapters=no',
        'chapter_skip_enabled=no',
        'auto_skip=no',
        'playlist_prefetch=no',
        'debug_mode=yes',
    }
    write_file(run_dir .. '/jumpskip.conf', table.concat(lines, '\n') .. '\n')
end

local function run_script(run_dir)
    local chunk, err = loadfile(run_dir .. '/jumpskip.lua')
    if not chunk then fail('cannot load jumpskip.lua: ' .. tostring(err)) end
    chunk()
end

local function segments()
    return mock.set_native['user-data/jumpskip/segments']
end

local function segment_summary(list)
    local parts = {}
    for _, seg in ipairs(list or {}) do
        parts[#parts + 1] = string.format('%s %.0f-%.0f', tostring(seg.kind), seg.start, seg['end'])
    end
    return table.concat(parts, ', ')
end

local function prepare(name, options)
    local run_dir = tmpdir()
    log('== %s (%s)', name, run_dir)
    os.execute('cp ' .. shell_quote(SCRIPT) .. ' ' .. shell_quote(run_dir .. '/jumpskip.lua'))
    write_config(run_dir, options)
    mkdir(run_dir .. '/cache')
    return run_dir
end

local function provider_response()
    return cjson.encode({
        intro = {start_sec = 10, end_sec = 40},
        outro = {start_sec = 1300, end_sec = 1390},
    })
end

-- ---------------------------------------------------------------------------
-- Scenario 1: online lookup stores the cache, offline run uses it without
--             touching the network.
-- ---------------------------------------------------------------------------
local function scenario_store_then_offline()
    local run_dir = prepare('store then offline', {offline = false})
    reset_mock(run_dir, function(url)
        if url:match('api%.introdb%.app') then
            return {status = 0, stdout = '200', body = provider_response()}
        end
        return {status = 0, stdout = '404', body = ''}
    end)
    run_script(run_dir)
    assert_true(mock.events['file-loaded'], 'file-loaded handler registered')
    mock.events['file-loaded']()

    local first = segments()
    assert_true(first and #first == 2, 'expected 2 segments after online query, got: ' .. segment_summary(first))
    assert_true(first[1].kind == 'intro' and first[1].start == 10, 'intro segment missing')

    local files = list_files(run_dir .. '/cache')
    assert_true(#files == 1, 'expected one cache file, found ' .. #files)
    log('   cache file: %s', files[1])

    -- Second run: offline mode, network must not be used.
    reset_mock(run_dir, function()
        fail('offline run must not issue HTTP requests')
    end)
    write_config(run_dir, {offline = true})
    run_script(run_dir)
    mock.events['file-loaded']()

    local cached = segments()
    assert_true(cached and #cached == 2, 'offline cache hit expected, got: ' .. segment_summary(cached))
    assert_true(#mock.requests == 0, 'offline run performed ' .. #mock.requests .. ' request(s)')
    log('   offline segments: %s', segment_summary(cached))
end

-- ---------------------------------------------------------------------------
-- Scenario 2: offline with empty cache stays silent and uses chapters only.
-- ---------------------------------------------------------------------------
local function scenario_offline_without_cache()
    local run_dir = prepare('offline without cache', {offline = true})
    reset_mock(run_dir, function()
        fail('offline run must not issue HTTP requests')
    end)
    run_script(run_dir)
    mock.events['file-loaded']()

    assert_true(#mock.requests == 0, 'offline run performed requests')
    local published = segments()
    assert_true(published and #published == 0, 'expected no provider segments')
    assert_true(#list_files(run_dir .. '/cache') == 0, 'offline run must not create cache files')
end

-- ---------------------------------------------------------------------------
-- Scenario 3: stale cache + failed refresh falls back to the cached segments.
-- ---------------------------------------------------------------------------
local function scenario_stale_fallback()
    local run_dir = prepare('stale fallback', {offline = false})
    reset_mock(run_dir, function(url)
        if url:match('api%.introdb%.app') then
            return {status = 0, stdout = '200', body = provider_response()}
        end
        return {status = 0, stdout = '404', body = ''}
    end)
    run_script(run_dir)
    mock.events['file-loaded']()
    assert_true(segments() and #segments() == 2, 'initial online query failed')

    -- Age the stored entry beyond its TTL.
    local cache_file = run_dir .. '/cache/' .. list_files(run_dir .. '/cache')[1]
    local stored = cjson.decode(read_file(cache_file))
    stored.saved_at = os.time() - 100 * 86400
    write_file(cache_file, cjson.encode(stored))

    reset_mock(run_dir, function()
        return {status = 7, stderr = 'Could not resolve host: api.introdb.app'}
    end)
    run_script(run_dir)
    mock.events['file-loaded']()

    assert_true(#mock.requests >= 1, 'stale entry should trigger a refresh attempt')
    local fallback = segments()
    assert_true(fallback and #fallback == 2,
        'stale cache fallback expected, got: ' .. segment_summary(fallback))
    log('   fallback segments: %s', segment_summary(fallback))
end

-- ---------------------------------------------------------------------------
-- Scenario 4: a fresh cache entry is used online as well (no provider call).
-- ---------------------------------------------------------------------------
local function scenario_fresh_cache_skips_network()
    local run_dir = prepare('fresh cache skips network', {offline = false})
    reset_mock(run_dir, function(url)
        if url:match('api%.introdb%.app') then
            return {status = 0, stdout = '200', body = provider_response()}
        end
        return {status = 0, stdout = '404', body = ''}
    end)
    run_script(run_dir)
    mock.events['file-loaded']()
    assert_true(segments() and #segments() == 2, 'initial online query failed')

    reset_mock(run_dir, function()
        fail('fresh cache hit must not issue HTTP requests')
    end)
    run_script(run_dir)
    mock.events['file-loaded']()

    assert_true(#mock.requests == 0, 'fresh cache hit performed ' .. #mock.requests .. ' request(s)')
    local cached = segments()
    assert_true(cached and #cached == 2, 'expected cached segments, got: ' .. segment_summary(cached))
    log('   cache-only segments: %s', segment_summary(cached))
end

-- ---------------------------------------------------------------------------
-- Scenario 5: entries without any external ID are found by title+episode.
-- ---------------------------------------------------------------------------
local function cache_hash(text)
    local hash = 5381
    for index = 1, #text do hash = (hash * 33 + text:byte(index)) % 4294967296 end
    return string.format('%08x', hash)
end

local function scenario_weak_key_lookup()
    local run_dir = prepare('weak key lookup', {offline = true})
    local weak = 'test show&y=&s=1&e=2&tv=1'
    local payload = {
        version = 1,
        saved_at = os.time(),
        duration = DURATION,
        general_resolved = false,
        weak_key = weak,
        media_info = {title = 'Test Show', is_tv = true, season = 1, episode = 2},
        providers = {{
            name = 'introdb',
            ok = true,
            duration = DURATION,
            segs = {{type = 'intro', label = 'Intro', provider = 'IntroDB', start_sec = 42, end_sec = 72}},
        }},
    }
    write_file(run_dir .. '/cache/jumpskip-cache-' .. cache_hash(weak) .. '.json', cjson.encode(payload))

    reset_mock(run_dir, function()
        fail('weak cache hit must not issue HTTP requests')
    end)
    run_script(run_dir)
    mock.events['file-loaded']()

    assert_true(#mock.requests == 0, 'weak cache hit performed requests')
    local cached = segments()
    assert_true(cached and #cached == 1, 'expected one cached segment, got: ' .. segment_summary(cached))
    assert_true(cached[1].start == 42, 'expected cached intro start 42, got ' .. tostring(cached[1].start))
end

-- ---------------------------------------------------------------------------
-- Scenario 6: Shift+a / menu entry caches every playlist file.
-- ---------------------------------------------------------------------------
local function scenario_playlist_download()
    local run_dir = prepare('playlist download', {offline = false})
    reset_mock(run_dir, function(url)
        if url:match('api%.introdb%.app') then
            return {status = 0, stdout = '200', body = provider_response()}
        end
        return {status = 0, stdout = '404', body = ''}
    end)
    mock.playlist = {
        {filename = PATH, duration = DURATION, title = 'Test Show S01E02'},
        {filename = '/videos/Test.Show.S01E03.tt1234568.mkv', duration = DURATION, title = 'Test Show S01E03'},
        {filename = '/videos/Test.Show.S01E04.tt1234569.mkv', duration = DURATION, title = 'Test Show S01E04'},
    }
    run_script(run_dir)
    mock.events['file-loaded']()
    assert_true(segments() and #segments() == 2, 'current file was not cached')

    local before = #list_files(run_dir .. '/cache')
    assert_true(before == 1, 'expected one cache file before download, found ' .. before)

    assert_true(mock.messages['jumpskip-cache-prefetch'], 'cache prefetch message registered')
    mock.messages['jumpskip-cache-prefetch']()
    mock.run_timers()

    local files = list_files(run_dir .. '/cache')
    assert_true(#files == 3, 'expected 3 cache files after playlist download, found ' .. #files)
    local current = segments()
    assert_true(current and #current == 2 and current[1].start == 10,
        'playback segments changed during download')
    log('   playlist download stored %d additional entr%s', #files - before, #files - before == 1 and 'y' or 'ies')
end

-- ---------------------------------------------------------------------------
local scenarios = {
    scenario_store_then_offline,
    scenario_offline_without_cache,
    scenario_stale_fallback,
    scenario_fresh_cache_skips_network,
    scenario_weak_key_lookup,
    scenario_playlist_download,
}

for _, scenario in ipairs(scenarios) do
    scenario()
end

log('PASS: all offline cache scenarios')
