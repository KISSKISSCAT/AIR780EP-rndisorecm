-- 自定义NTP服务器列表
local ntp_servers = {
    "ntp.ntsc.ac.cn",
    "pool.ntp.org"
}

-- 模块级变量：当前服务器索引
local current_server_index = 1

-- 打印详细时间信息
local function print_time_details()
    -- 获取本地时间字符串
    log.info("ntp", "本地时间字符串", os.date())
    
    -- 获取UTC时间字符串
    log.info("ntp", "UTC时间字符串", os.date("!%c"))
    
    -- 格式化本地时间字符串
    log.info("ntp", "格式化本地时间", os.date("%Y-%m-%d %H:%M:%S"))
    
    -- 格式化UTC时间字符串
    log.info("ntp", "格式化UTC时间", os.date("!%Y-%m-%d %H:%M:%S"))
    
    -- RTC时钟原始数据(UTC时间)
    local rtc_time = rtc.get()
    if rtc_time and type(rtc_time) == "table" then
        log.info("ntp", "RTC时钟(UTC)", json.encode(rtc_time))
    else
        log.info("ntp", "RTC时钟(UTC)", "N/A")
    end
    
    -- 本地时间戳(秒级)
    log.info("ntp", "本地时间戳", os.time())
    
    -- 获取本地时间的table
    local local_struct_time = os.date("*t")
    if local_struct_time and type(local_struct_time) == "table" then
        log.info("ntp", "本地时间结构", json.encode(local_struct_time))
    else
        log.info("ntp", "本地时间结构", "N/A")
    end
    
    -- 打印高精度时间戳
    local ntp_time = socket.ntptm()
    if ntp_time and type(ntp_time) == "table" and ntp_time.tsec then
        log.info("ntp", "高精度时间戳", string.format("%u.%03d", ntp_time.tsec, ntp_time.tms))
        log.info("ntp", "NTP延迟(ms)", ntp_time.ndeley or "N/A")
        if ntp_time and type(ntp_time) == "table" then
            log.info("ntp", "NTP数据", json.encode(ntp_time))
        end
    end
end

-- 执行一次NTP同步
local function perform_sync(retry_count)
    retry_count = retry_count or 0
    local max_retries = 3
    
    -- 选择NTP服务器(循环使用)
    local ntp_server = ntp_servers[current_server_index]
    log.info("ntp", "开始同步, 服务器:", ntp_server)
    
    -- 发起NTP同步
    socket.sntp(ntp_server)
    
    -- 等待同步结果(成功：NTP_UPDATE, 失败：超时)
    local sync_success = sys.waitUntil("NTP_UPDATE", 8000)  -- 等待8秒, 让底层完成所有尝试
    
    -- 额外等待1秒, 确保底层完成其他服务器尝试（避免后续调试日志干扰）
    if sync_success then
        sys.wait(1000)
    end
    
    if sync_success then
        -- 同步成功, 打印详细状态
        log.info("ntp", "========== NTP同步后状态 ==========")
        print_time_details()
        log.info("ntp", "时间同步成功！")
        log.info("ntp", "========== 时间同步成功 ==========")
        
        -- 下次使用下一个服务器
        current_server_index = current_server_index % #ntp_servers + 1
        return true
    else
        -- 同步失败
        log.warn("ntp", "时间同步失败, 服务器:", ntp_server, "重试次数:", retry_count)
        
        -- 切换到下一个服务器
        current_server_index = current_server_index % #ntp_servers + 1
        
        -- 如果重试次数未达到上限, 则立即重试
        if retry_count < max_retries then
            log.info("ntp", "立即重试...")
            return perform_sync(retry_count + 1)  -- 递归重试（无间隔）
        else
            log.error("ntp", "时间同步失败, 已达到最大重试次数:", max_retries)
            return false
        end
    end
end

-- NTP定时同步任务(每小时同步一次)
local function ntp_sync_task()
    log.info("ntp", "NTP定时同步任务启动")
    
    -- 先执行一次同步
    log.info("ntp", "设备启动, 执行首次时间同步")
    perform_sync()
    
    -- 然后每小时同步一次
    while true do
        log.info("ntp", "等待1小时后再次同步...")
        sys.wait(3600 * 1000)
        
        log.info("ntp", "定时同步触发")
        perform_sync()
    end
end

-- NTP错误处理
sys.subscribe("NTP_ERROR", function(err_info)
    log.error("ntp", "同步错误:", err_info or "未知错误")
end)

-- 启动NTP同步
local function start_ntp_sync()
    log.info("ntp", "启动NTP时间同步服务")
    sys.taskInit(ntp_sync_task)
end

-- 停止NTP同步(目前没有停止机制, task会一直运行)
local function stop_ntp_sync()
    log.warn("ntp", "NTP同步不支持停止操作")
end

-- 立即执行一次同步
local function sync_now()
    log.info("ntp", "请求立即同步时间")
    -- 直接执行同步
    sys.taskInit(function()
        perform_sync()
    end)
end

-- 获取同步状态
local function get_status()
    local status = {
        is_synced = false,
        last_sync_time = 0,
        current_server = "",
        server_list = ntp_servers
    }
    
    -- 判断时间是否已同步(年份>2020表示已同步)
    local tm = os.date("*t")
    status.is_synced = (tm.year > 2020)
    
    -- 获取高精度时间(如果可用)
    local ntp_time = socket.ntptm()
    if ntp_time and type(ntp_time) == "table" and ntp_time.tsec then
        status.last_sync_time = ntp_time.tsec
    end
    
    return status
end

-- 返回模块接口
return {
    start = start_ntp_sync,
    stop = stop_ntp_sync,
    sync_now = sync_now,
    get_status = get_status,
    print_time = print_time_details,
    servers = ntp_servers
}

