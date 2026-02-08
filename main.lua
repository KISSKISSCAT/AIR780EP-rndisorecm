PROJECT = "rndisandecm"
VERSION = "0.0.1"
log.setLevel("DEBUG")
log.info("main", PROJECT, VERSION)

-- 用户代码开始---------------------------------------------

local sys = require("sys")
local network = require("network")
local mobile_info = require("mobile_info")
local ntp = require("ntp")
local sms_control = require("sms_control")
local gpio_contro = require("gpio_contro")

-- 看门狗初始化(如果内核支持)
if wdt then
    wdt.init(9000)
    sys.timerLoopStart(wdt.feed, 3000)
end

log.info("main", "开机原因", pm.lastReson())

-- 设置 DNS
socket.setDNS(nil, 1, "119.29.29.29")
socket.setDNS(nil, 2, "223.5.5.5")

-- SIM 自动恢复, 周期性获取小区信息, 网络遇到严重故障时尝试自动恢复等功能
mobile.setAuto(10000, 300000, 8, true, 120000)

sys.taskInit(network.start_network)

-- 网络就绪后执行
sys.subscribe("IP_READY", function()
    -- 打印网络信息
    mobile_info.print_network_status()
    
    -- 启动NTP时间同步
    ntp.start()
    
    -- 启动短信接收任务
    sms_control.start()
    
    -- 启动gpio相关
    gpio_contro.start()
end)

-- 检测网络超时（30秒）
sys.taskInit(function()
    log.info("main", "等待网络就绪 最多30秒...")
    if not sys.waitUntil("IP_READY", 30000) then
        log.error("main", "没有检测到网络连接！")
        log.error("main", "可能原因: 未插卡、SIM卡无效、无网络覆盖")
        
        -- 打印当前网络状态
        mobile_info.print_network_status()
        
        -- 等待3秒后关机
        log.warn("main", "3秒后关机...")
        sys.wait(3000)
        
        -- 执行关机
        if pm and pm.shutdown then
            pm.shutdown()
        elseif rtos and rtos.poweroff then
            rtos.poweroff()
        else
            while true do sys.wait(1000) end
        end
    end
end)

-- 测试：按键GPIO电平检测（已注释掉, 不再打印调试日志）
-- sys.taskInit(function()
--     sys.wait(5000)  -- 等待5秒让系统启动完成
--     log.info("test", "开始测试按键GPIO46, 每500ms打印一次电平")
--     log.info("test", "请按下按键, 观察电平变化（按下应为0, 释放应为1）")
--     
--     while true do
--         local level = gpio.get(46)  -- 读取GPIO46电平
--         log.info("test", "GPIO46 电平:", level, level == 0 and "(按下)" or "(释放)")
--         sys.wait(500)
--     end
-- end)

-- 用户代码已结束---------------------------------------------
-- 结尾总是这一句
sys.run()
-- sys.run()之后后面不要加任何语句!!!!!