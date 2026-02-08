local sys = require("sys")
local network = require("network")

-- 短信处理函数
local function sms_handler(num, txt)
    num = num or "未知号码"
    txt = txt or ""
    
    -- 触发LED闪烁(5秒快闪)
    local gpio_contro = require("gpio_contro")
    if gpio_contro.blink_for_sms then
        gpio_contro.blink_for_sms()
    end
    
    -- 解析 SETNETWORK 命令
    if txt and txt:match("^SETNETWORK=%d$") then
        local mode = tonumber(txt:match("^SETNETWORK=(%d)$"))
        log.info("sms", "检测到网络模式切换命令, 模式:", mode)
        
        -- 查询当前模式
        if network.get_usb_mode then
            log.info("sms", "切换前USB模式:", network.get_usb_mode())
        end
        
        if mode == 1 then
            log.info("sms", "切换到 RNDIS 模式")
            local success = network.start_rndis()
            if success then
                log.info("sms", "RNDIS模式切换成功, 请等待2-3秒让USB重新枚举")
            else
                log.error("sms", "RNDIS模式切换失败")
            end
            log.info("sms", "提示：如果电脑网络未变化, 请尝试重新插拔USB或等待10-20秒")
        elseif mode == 2 then
            log.info("sms", "切换到 ECM 模式")
            local success = network.start_ecm()
            if success then
                log.info("sms", "ECM模式切换成功, 请等待2-3秒让USB重新枚举")
            else
                log.error("sms", "ECM模式切换失败")
            end
            log.info("sms", "提示：如果电脑网络未变化, 请尝试重新插拔USB或等待10-20秒")
        else
            log.warn("sms", "接收到了不支持的模式:", mode)
        end
        
        -- 3秒后查询切换后的模式
        sys.timerStart(function()
            if network.get_usb_mode then
                log.info("sms", "切换后USB模式:", network.get_usb_mode())
            end
        end, 3000)
    end
end

-- 短信接收任务
local function receive_sms_task()
    while true do
        local ret, num, txt = sys.waitUntil("SMS_INC", 30000)
        
        -- 记录所有短信信息, 不管是否完整
        if ret then
            -- 格式化显示, 确保即使参数缺失也能看到部分信息
            num = num or "未知号码"
            txt = txt or "(空内容)"
            log.info("sms", "收到短信 [号码:" .. tostring(num) .. "] [内容:" .. tostring(txt) .. "]")
            
            -- 处理短信
            sms_handler(num, txt)
        end
    end
end

-- 启动短信接收
local function start()
    log.info("sms", "启动短信接收任务")
    sys.taskInit(receive_sms_task)
end

return {
    start = start
}
