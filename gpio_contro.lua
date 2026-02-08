local sys = require("sys")

-- LED引脚配置(可以根据实际情况修改)
local LED_PIN = 27

-- POWER键引脚配置(AIR780EP模块)
local POWER_KEY_PIN = 46  -- POWER键连接的GPIO引脚, 根据实际硬件修改

-- LED状态定义
local LED_STATE = {
    OFF = 0,           -- 关闭
    ON = 1,            -- 常亮
    BLINK_SLOW = 2,    -- 慢闪(1秒周期)- 网络连接
    BLINK_FAST = 3,    -- 快闪(200ms周期)- 短信
    BLINK_CUSTOM = 4   -- 自定义闪烁 - 网络切换
}

-- 当前LED状态
local current_state = LED_STATE.OFF
local blink_count = 0     -- 闪烁次数

-- POWER键防抖相关变量
local power_key_pressed = false  -- 按键按下状态
local power_key_press_time = 0   -- 按键按下时间戳(毫秒)
local power_key_debounce_time = 200  -- 防抖时间(毫秒)
local power_switch_enabled = true  -- 允许切换开关(防止连续快速切换)

-- 前向声明：所有函数定义在调用之前（解决Lua local function作用域问题）

local function stop_current_blink()
    blink_count = 0
end

local function blink_for_network()
    -- 只有当前不在闪烁状态时才执行(避免重复触发)
    if current_state ~= LED_STATE.BLINK_SLOW or blink_count <= 0 then
        stop_current_blink()
        current_state = LED_STATE.BLINK_SLOW
        blink_count = 5  -- 闪烁5次
        log.info("gpio", "网络连接, LED慢闪5次")
    end
end

local function blink_for_sms()
    stop_current_blink()
    current_state = LED_STATE.BLINK_FAST
    blink_count = 5  -- 闪烁5次
    log.info("gpio", "收到短信, LED快闪5次")
end

local function blink_for_network_switch()
    stop_current_blink()
    current_state = LED_STATE.BLINK_CUSTOM
    blink_count = 3  -- 闪烁3次
    log.info("gpio", "切换网络, LED闪烁3次")
end

local function switch_network_mode()
    log.info("gpio", "=====================================")
    log.info("gpio", "[开始] 切换网络模式")
    
    local network = require("network")
    local current_mode = network.get_usb_mode()
    log.info("gpio", "[信息] 当前USB模式:", current_mode)
    
    local new_mode
    if current_mode == "RNDIS" then
        new_mode = network.NETWORK_MODE.ECM
        log.info("gpio", "[信息] 目标模式: ECM")
    else
        new_mode = network.NETWORK_MODE.RNDIS
        log.info("gpio", "[信息] 目标模式: RNDIS")
    end
    
    -- 执行切换
    log.info("gpio", "[执行] 正在调用 network.start_*()...")
    local success
    if new_mode == network.NETWORK_MODE.RNDIS then
        log.info("gpio", "[执行] 调用 network.start_rndis()...")
        success = network.start_rndis()
    else
        log.info("gpio", "[执行] 调用 network.start_ecm()...")
        success = network.start_ecm()
    end
    
    -- 切换结果反馈
    if success then
        log.info("gpio", "[结果] 函数返回: true (成功)")
        blink_for_network_switch()
        log.info("gpio", "✓ 网络模式切换成功")
        log.info("gpio", "[验证] 新网络模式:", network.get_usb_mode())
    else
        log.error("gpio", "[结果] 函数返回: false (失败)")
        log.error("gpio", "✗ 网络模式切换失败")
        log.error("gpio", "建议: 检查模块是否支持该模式,或查看network.lua日志")
    end
    log.info("gpio", "=====================================")
end

-- 初始化LED
local function init_led()
    gpio.setup(LED_PIN, 0)  -- 设置GPIO为输出模式, 初始关闭
    log.info("gpio", "指示灯已初始化:", LED_PIN)
end

-- 初始化POWER键（改用轮询方式, 更可靠）
local function init_power_key()
    -- 设置POWER键为输入模式, 上拉电阻
    gpio.setup(POWER_KEY_PIN, function(pin)
        log.info("gpio", "POWER键中断触发, 但使用轮询方式检测")
    end, gpio.PULLUP)
    log.info("gpio", "POWER键已初始化:", POWER_KEY_PIN, "使用轮询检测方式")
    
    -- 启动轮询任务检测按键
    sys.taskInit(function()
        log.info("gpio", "启动按键轮询任务,每50ms检测一次")
        while true do
            local level = gpio.get(POWER_KEY_PIN)
            
            if level == 0 then
                -- 按键按下
                if not power_key_pressed then
                    power_key_pressed = true
                    power_key_press_time = os.clock() * 100  -- 高精度时间（0.01秒精度）
                    log.info("gpio", "[按键事件] POWER键已按下")
                end
            else
                -- 按键释放
                if power_key_pressed then
                    local press_duration = (os.clock() * 100 - power_key_press_time) * 10  -- 转换为毫秒
                    power_key_pressed = false
                    log.info("gpio", "[按键事件] POWER键已释放 (时长:", string.format("%.0f", press_duration), "ms)")
                    
                    -- 判断按键时长
                    if press_duration >= 50 and press_duration <= 2000 then
                        log.info("gpio", "[通过] 按键时长有效 (", press_duration, "ms)")
                        
                        if power_switch_enabled then
                            log.info("gpio", "[执行] 开始切换网络模式...")
                            switch_network_mode()  -- 现在函数已定义, 可以调用
                            
                            -- 锁定2秒
                            power_switch_enabled = false
                            sys.timerStart(function()
                                power_switch_enabled = true
                                log.info("gpio", "[解锁] 可以再次切换")
                            end, 2000)
                        else
                            log.warn("gpio", "[锁定] 2秒内不能重复切换")
                        end
                    else
                        log.warn("gpio", "[忽略] 按键时长不符合 (", press_duration, "ms)")
                    end
                end
            end
            
            sys.wait(50)  -- 每50ms检测一次
        end
    end)
end

-- 停止当前闪烁
local function stop_current_blink()
    blink_count = 0
end

-- LED控制任务
local function led_control_task()
    while true do
        if current_state == LED_STATE.OFF then
            gpio.set(LED_PIN, 0)
            sys.wait(500)
            
        elseif current_state == LED_STATE.ON then
            gpio.set(LED_PIN, 1)
            sys.wait(500)
            
        elseif current_state == LED_STATE.BLINK_SLOW then
            -- 慢闪：亮200ms, 灭800ms(一个周期1秒)
            if blink_count > 0 then
                gpio.set(LED_PIN, 1)
                sys.wait(200)
                gpio.set(LED_PIN, 0)
                sys.wait(800)
                blink_count = blink_count - 1
            else
                stop_current_blink()
                current_state = LED_STATE.OFF
            end
            
        elseif current_state == LED_STATE.BLINK_FAST then
            -- 快闪：亮100ms, 灭100ms(一个周期200ms)
            if blink_count > 0 then
                gpio.set(LED_PIN, 1)
                sys.wait(100)
                gpio.set(LED_PIN, 0)
                sys.wait(100)
                blink_count = blink_count - 1
            else
                stop_current_blink()
                current_state = LED_STATE.OFF
            end
            
        elseif current_state == LED_STATE.BLINK_CUSTOM then
            -- 自定义闪烁：闪烁指定次数
            if blink_count > 0 then
                gpio.set(LED_PIN, 1)
                sys.wait(200)
                gpio.set(LED_PIN, 0)
                sys.wait(200)
                blink_count = blink_count - 1
            else
                stop_current_blink()
                current_state = LED_STATE.OFF
            end
        end
    end
end

-- 网络连接后慢速闪烁5次
local function blink_for_network()
    -- 只有当前不在闪烁状态时才执行(避免重复触发)
    if current_state ~= LED_STATE.BLINK_SLOW or blink_count <= 0 then
        stop_current_blink()
        current_state = LED_STATE.BLINK_SLOW
        blink_count = 5  -- 闪烁5次
        log.info("gpio", "网络连接, LED慢闪5次")
    end
end

-- 短信来了快速闪烁5次(高优先级, 会中断其他闪烁)
local function blink_for_sms()
    stop_current_blink()
    current_state = LED_STATE.BLINK_FAST
    blink_count = 5  -- 闪烁5次
    log.info("gpio", "收到短信, LED快闪5次")
end

-- 切换网络快速闪烁3次
local function blink_for_network_switch()
    stop_current_blink()
    current_state = LED_STATE.BLINK_CUSTOM
    blink_count = 3  -- 闪烁3次
    log.info("gpio", "切换网络, LED闪烁3次")
end

-- 切换网络模式（移动到前面, 确保在init_power_key之前定义）
local function switch_network_mode()
    log.info("gpio", "=====================================")
    log.info("gpio", "[开始] 切换网络模式")
    
    local network = require("network")
    local current_mode = network.get_usb_mode()
    log.info("gpio", "[信息] 当前USB模式:", current_mode)
    
    local new_mode
    if current_mode == "RNDIS" then
        new_mode = network.NETWORK_MODE.ECM
        log.info("gpio", "[信息] 目标模式: ECM")
    else
        new_mode = network.NETWORK_MODE.RNDIS
        log.info("gpio", "[信息] 目标模式: RNDIS")
    end
    
    -- 执行切换
    log.info("gpio", "[执行] 正在调用 network.start_*()...")
    local success
    if new_mode == network.NETWORK_MODE.RNDIS then
        log.info("gpio", "[执行] 调用 network.start_rndis()...")
        success = network.start_rndis()
    else
        log.info("gpio", "[执行] 调用 network.start_ecm()...")
        success = network.start_ecm()
    end
    
    -- 切换结果反馈
    if success then
        log.info("gpio", "[结果] 函数返回: true (成功)")
        blink_for_network_switch()
        log.info("gpio", "✓ 网络模式切换成功")
        log.info("gpio", "[验证] 新网络模式:", network.get_usb_mode())
    else
        log.error("gpio", "[结果] 函数返回: false (失败)")
        log.error("gpio", "✗ 网络模式切换失败")
        log.error("gpio", "建议: 检查模块是否支持该模式,或查看network.lua日志")
    end
    log.info("gpio", "=====================================")
end

-- 启动网络状态指示灯
local function start()
    init_led()
    init_power_key()  -- 初始化POWER键
    sys.taskInit(led_control_task)
    
    -- 检查当前网络状态
    if mobile.status and type(mobile.status) == "function" then
        local status = mobile.status(0)
        if status and (status == 1 or status == 5) then  -- 1=已注册, 5=已注册漫游
            log.info("gpio", "检测到网络已连接, LED慢闪5次")
            blink_for_network()
        end
    end
    
    -- 监听网络状态
    sys.subscribe("IP_READY", function()
        log.info("gpio", "网络已连接, LED慢闪5次")
        blink_for_network()
    end)
    
    -- 监听短信
    sys.subscribe("SMS_INC", function()
        blink_for_sms()
    end)
    
    -- 监听网络切换(自定义事件)
    sys.subscribe("NETWORK_SWITCH", function()
        blink_for_network_switch()
    end)
end

return {
    start = start,
    blink_for_network_switch = blink_for_network_switch,  -- 导出函数供外部调用
    switch_network_mode = switch_network_mode  -- 导出按键切换函数
}
