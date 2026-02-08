-- 网络模式配置文件路径
local NETWORK_MODE_FILE = "/network_mode.conf"

-- 网络模式常量
local NETWORK_MODE = {
    RNDIS = 1,
    ECM = 2
}

-- 保存网络模式到文件
local function save_network_mode(mode)
    local file = io.open(NETWORK_MODE_FILE, "w")
    if file then
        file:write(tostring(mode))
        file:close()
        log.info("network", "网络模式已保存到文件:", mode)
        return true
    else
        log.error("network", "保存网络模式失败")
        return false
    end
end

-- 从文件读取网络模式
local function load_network_mode()
    local file = io.open(NETWORK_MODE_FILE, "r")
    if file then
        local mode = tonumber(file:read("*a"))
        file:close()
        if mode and (mode == NETWORK_MODE.RNDIS or mode == NETWORK_MODE.ECM) then
            log.info("network", "从文件读取网络模式:", mode)
            return mode
        end
    end
    log.info("network", "使用默认网络模式: RNDIS")
    return NETWORK_MODE.RNDIS  -- 默认模式
end

-- 获取当前USB模式
local function get_usb_mode()
    local mode = load_network_mode()
    return mode == NETWORK_MODE.RNDIS and "RNDIS" or "ECM"
end

-- 运行 ECM 模式任务
local function ecm_task()
    log.info("network", "准备切换到ECM模式...")
    
    local fly_sign = mobile.flymode(0, true)
    if fly_sign then
        log.info("network", "✓ 进入飞行模式成功")
        log.info("network", "正在配置ECM模式 (mobile.CONF_USB_ETHERNET = 7)...")
        
        local config_result = false
        if mobile.CONF_USB_ETHERNET then
            config_result = mobile.config(mobile.CONF_USB_ETHERNET, 7)
        else
            log.error("network", "✗ mobile.CONF_USB_ETHERNET 常量不存在")
        end
        
        log.info("network", "ECM配置结果:", config_result)
        
        if config_result then
            save_network_mode(NETWORK_MODE.ECM)
            log.info("network", "✓ ECM模式配置成功")
        else
            log.error("network", "✗ ECM模式配置失败")
        end
        
        log.info("network", "正在退出飞行模式...")
        mobile.flymode(0, false)
        log.info("network", "✓ 已退出飞行模式")
        
        return config_result
    else
        log.error("network", "✗ 进入飞行模式失败, ECM模式无法启动")
        return false
    end
end

-- 运行 RNDIS 模式任务
local function rndis_task()
    log.info("network", "准备切换到RNDIS模式...")
    
    local fly_sign = mobile.flymode(0, true)
    if fly_sign then
        log.info("network", "✓ 进入飞行模式成功")
        log.info("network", "正在配置RNDIS模式 (mobile.CONF_USB_ETHERNET = 3)...")
        
        local config_result = false
        if mobile.CONF_USB_ETHERNET then
            config_result = mobile.config(mobile.CONF_USB_ETHERNET, 3)
        else
            log.error("network", "✗ mobile.CONF_USB_ETHERNET 常量不存在")
        end
        
        log.info("network", "RNDIS配置结果:", config_result)
        
        if config_result then
            save_network_mode(NETWORK_MODE.RNDIS)
            log.info("network", "✓ RNDIS模式配置成功")
        else
            log.error("network", "✗ RNDIS模式配置失败")
        end
        
        log.info("network", "正在退出飞行模式...")
        mobile.flymode(0, false)
        log.info("network", "✓ 已退出飞行模式")
        
        return config_result
    else
        log.error("network", "✗ 进入飞行模式失败, RNDIS模式无法启动")
        return false
    end
end


-- 启动网络模式(根据保存的模式)
local function start_network()
    local mode = load_network_mode()
    if mode == NETWORK_MODE.ECM then
        log.info("network", "启动保存的ECM模式")
        return ecm_task()
    else
        log.info("network", "启动保存的RNDIS模式")
        return rndis_task()
    end
end

return {
    start_ecm = ecm_task,
    start_rndis = rndis_task,
    start_network = start_network,
    get_usb_mode = get_usb_mode,
    NETWORK_MODE = NETWORK_MODE
}