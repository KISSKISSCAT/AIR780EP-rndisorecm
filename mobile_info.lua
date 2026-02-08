local sys = require "sys"

-- 运营商映射表(仅用于显示)
local operator_map = {
    ["46000"] = { name = "中国移动", code = "CMCC", apn = "cmnet" },
    ["46001"] = { name = "中国联通", code = "CUCC", apn = "3gnet" },
    ["46002"] = { name = "中国移动", code = "CMCC", apn = "cmnet" },
    ["460020"] = { name = "中国移动", code = "CMCC", apn = "cmnet" }, -- 新增, 匹配你的 IMSI 前6位
    ["46003"] = { name = "中国电信", code = "CTCC", apn = "ctnet" },
    ["46006"] = { name = "中国联通", code = "CUCC", apn = "3gnet" },
    ["46007"] = { name = "中国电信", code = "CTCC", apn = "ctnet" }
}

-- 检测运营商
local function detect_operator()
    -- 返回一个保证安全的表, 不再使用映射表
    local imsi = "N/A"
    if mobile.imsi and type(mobile.imsi) == "function" then
        local imsi_val = mobile.imsi(0)
        if imsi_val and type(imsi_val) == "string" and #imsi_val >= 6 then
            imsi = imsi_val
        end
    end
    
    -- 简单判断运营商
    local operator_name = "未知运营商"
    if imsi ~= "N/A" then
        local prefix = string.sub(imsi, 1, 5)
        if prefix == "46000" or prefix == "46002" or prefix == "460020" then
            operator_name = "中国移动"
        elseif prefix == "46001" or prefix == "46006" then
            operator_name = "中国联通"
        elseif prefix == "46003" or prefix == "46007" then
            operator_name = "中国电信"
        end
    end
    
    return {
        name = operator_name,
        code = "UNKNOWN",
        apn = ""
    }
end

-- 获取网络状态信息
local function get_network_status()
    local status = {}
    
    -- 判断 SIM 卡就绪
    local sim_ready = false
    local ok1, simstate = pcall(function()
        if mobile.simstate and type(mobile.simstate) == "function" then
            return mobile.simstate(0)
        end
        return nil
    end)
    if ok1 and simstate and simstate == 1 then
        sim_ready = true
    else
        -- 某些固件没有 simstate, 则通过能否读到 IMSI 判断
        local ok2, imsi = pcall(function()
            if mobile.imsi and type(mobile.imsi) == "function" then
                return mobile.imsi(0)
            end
            return nil
        end)
        if ok2 and imsi and type(imsi) == "string" and imsi ~= "" then
            sim_ready = true
        end
    end
    status.sim_ready = sim_ready
    
    -- 获取基本信息(带函数存在性检查)
    local ok3, imsi_val = pcall(function()
        if mobile.imsi and type(mobile.imsi) == "function" then
            return mobile.imsi(0)
        end
        return nil
    end)
    status.imsi = (ok3 and imsi_val and type(imsi_val) == "string") and imsi_val or "N/A"
    
    local ok4, iccid = pcall(function()
        if mobile.iccid and type(mobile.iccid) == "function" then
            return mobile.iccid(0)
        end
        return nil
    end)
    status.iccid = (ok4 and iccid and type(iccid) == "string") and iccid or "N/A"
    
    local ok5, rssi = pcall(function()
        if mobile.rssi and type(mobile.rssi) == "function" then
            return mobile.rssi(0)
        end
        return nil
    end)
    status.signal = (ok5 and rssi and type(rssi) == "number") and rssi or 0
    
    status.operator_info = detect_operator()
    
    return status
end

-- 网络注册状态映射表
local reg_status_map = {
    [mobile.UNREGISTER or 0] = "未注册",
    [mobile.REGISTERED or 1] = "已注册本地网络",
    [mobile.SEARCH or 2] = "正在搜索中",
    [mobile.DENIED or 3] = "注册被拒绝",
    [mobile.UNKNOW or 4] = "未知状态",
    [mobile.REGISTERED_ROAMING or 5] = "已注册漫游",
    [mobile.SMS_ONLY_REGISTERED or 6] = "已注册,仅SMS",
    [mobile.SMS_ONLY_REGISTERED_ROAMING or 7] = "已注册,漫游,仅SMS",
    [mobile.EMERGENCY_REGISTERED or 8] = "已注册,紧急服务",
    [mobile.CSFB_NOT_PREFERRED_REGISTERED or 9] = "已注册,非主要服务",
    [mobile.CSFB_NOT_PREFERRED_REGISTERED_ROAMING or 10] = "已注册,非主要服务,漫游"
}

-- 获取网络注册状态描述
local function get_reg_status_desc(status)
    return reg_status_map[status] or "未知"
end

-- 获取完整的网络状态信息(增强版)
local function get_enhanced_network_status()
    local status = get_network_status()
    
    -- 网络注册状态
    local ok1, reg_status = pcall(function() 
        if mobile.status and type(mobile.status) == "function" then
            return mobile.status(0)
        end
        return nil
    end)
    if ok1 and reg_status and type(reg_status) == "number" then
        status.reg_status = reg_status
        status.reg_status_desc = get_reg_status_desc(reg_status)
    end
    
    -- 模块IMEI
    local ok2, imei = pcall(function()
        if mobile.imei and type(mobile.imei) == "function" then
            return mobile.imei(0)
        end
        return nil
    end)
    status.imei = (ok2 and imei and type(imei) == "string") and imei or "N/A"
    
    -- 模块SN
    local ok2a, sn = pcall(function()
        if mobile.sn and type(mobile.sn) == "function" then
            return mobile.sn()
        end
        return nil
    end)
    if ok2a and sn then
        if type(sn) == "string" then
            status.sn = sn
        elseif type(sn) == "userdata" and sn.toHex then
            status.sn = sn:toHex()
        else
            status.sn = "N/A"
        end
    else
        status.sn = "N/A"
    end
    
    -- 模块MUID
    local ok2b, muid = pcall(function()
        if mobile.muid and type(mobile.muid) == "function" then
            return mobile.muid()
        end
        return nil
    end)
    status.muid = (ok2b and muid and type(muid) == "string") and muid or "N/A"
    
    -- 固件版本
    local ok3, fwver = pcall(function()
        if mobile.fwver and type(mobile.fwver) == "function" then
            return mobile.fwver()
        end
        return nil
    end)
    status.fwver = (ok3 and fwver and type(fwver) == "string") and fwver or "N/A"
    
    -- APN信息
    local ok4, apn = pcall(function()
        if mobile.apn and type(mobile.apn) == "function" then
            return mobile.apn(0, 0)
        end
        return nil
    end)
    status.apn = (ok4 and apn and type(apn) == "string") and apn or "N/A"
    
    -- 数据流量统计
    local ok4a, uplinkGB, uplinkB, downlinkGB, downlinkB = pcall(function()
        if mobile.dataTraffic and type(mobile.dataTraffic) == "function" then
            return mobile.dataTraffic()
        end
        return nil, nil, nil, nil
    end)
    if ok4a and uplinkGB and uplinkB and downlinkGB and downlinkB then
        status.data_traffic = {
            uplinkGB = uplinkGB,
            uplinkB = uplinkB,
            downlinkGB = downlinkGB,
            downlinkB = downlinkB,
            uplink_total_bytes = uplinkGB * 1024 * 1024 * 1024 + uplinkB,
            downlink_total_bytes = downlinkGB * 1024 * 1024 * 1024 + downlinkB
        }
    end
    
    -- 详细信号质量 (4G)
    local ok5, rsrp = pcall(function()
        if mobile.rsrp and type(mobile.rsrp) == "function" then
            return mobile.rsrp(0)
        end
        return nil
    end)
    status.rsrp = (ok5 and rsrp and type(rsrp) == "number") and rsrp or 0
    
    local ok6, rsrq = pcall(function()
        if mobile.rsrq and type(mobile.rsrq) == "function" then
            return mobile.rsrq(0)
        end
        return nil
    end)
    status.rsrq = (ok6 and rsrq and type(rsrq) == "number") and rsrq or 0
    
    local ok7, snr = pcall(function()
        if mobile.snr and type(mobile.snr) == "function" then
            return mobile.snr(0)
        end
        return nil
    end)
    status.snr = (ok7 and snr and type(snr) == "number") and snr or 0
    
    -- CSQ信号强度(如果支持)
    local ok8, csq = pcall(function()
        if mobile.csq and type(mobile.csq) == "function" then
            return mobile.csq()
        end
        return nil
    end)
    status.csq = (ok8 and csq and type(csq) == "number") and csq or nil
    
    -- SIM卡槽信息(如果支持)
    local ok9, simid = pcall(function()
        if mobile.simid and type(mobile.simid) == "function" then
            return mobile.simid()
        end
        return nil
    end)
    status.simid = (ok9 and simid and type(simid) == "number") and simid or nil

    -- 手机号(如果支持, 注意：只有写入了手机号才能读出)
    local ok9a, number = pcall(function()
        if mobile.number and type(mobile.number) == "function" then
            return mobile.number(0)
        end
        return nil
    end)
    status.number = (ok9a and number and type(number) == "string" and number ~= "") and number or "未设置"
    
    -- 服务小区详细信息(scell)
    local ok9b, scell = pcall(function()
        if mobile.scell and type(mobile.scell) == "function" then
            return mobile.scell()
        end
        return nil
    end)
    status.scell = (ok9b and scell and type(scell) == "table") and scell or nil
    
    -- 服务小区ECI
    local ok9c, eci = pcall(function()
        if mobile.eci and type(mobile.eci) == "function" then
            return mobile.eci()
        end
        return nil
    end)
    status.eci = (ok9c and eci and type(eci) == "number") and eci or nil
    
    -- 服务小区TAC/LAC
    local ok9d, tac = pcall(function()
        if mobile.tac and type(mobile.tac) == "function" then
            return mobile.tac()
        end
        return nil
    end)
    status.tac = (ok9d and tac and type(tac) == "number") and tac or nil
    
    -- 服务小区eNBID
    local ok9e, enbid = pcall(function()
        if mobile.enbid and type(mobile.enbid) == "function" then
            return mobile.enbid()
        end
        return nil
    end)
    status.enbid = (ok9e and enbid and type(enbid) == "number") and enbid or nil
    
    -- 基站信息(需要先请求)
    local ok10, cell_info = pcall(function()
        if mobile.getCellInfo and type(mobile.getCellInfo) == "function" then
            -- 先请求基站信息
            if mobile.reqCellInfo and type(mobile.reqCellInfo) == "function" then
                mobile.reqCellInfo(0)
            end
            sys.wait(100)  -- 等待100ms让基站信息返回
            return mobile.getCellInfo(0)
        end
        return nil
    end)
    if ok10 and cell_info and type(cell_info) == "table" then
        status.cell_info = cell_info
    else
        status.cell_info = nil
    end
    
    -- 基站时间同步状态
    local ok11, sync_time_enabled = pcall(function()
        if mobile.syncTime and type(mobile.syncTime) == "function" then
            return mobile.syncTime()
        end
        return nil
    end)
    status.sync_time_enabled = (ok11 and sync_time_enabled ~= nil) and sync_time_enabled or nil
    
    -- IP地址(多种方式获取)
    local ip_addr = "N/A"
    
    -- 方式1: 使用 mobile.ip()
    local ok11, mobile_ip = pcall(function()
        if mobile.ip and type(mobile.ip) == "function" then
            return mobile.ip(0)
        end
        return nil
    end)
    if ok11 and mobile_ip and type(mobile_ip) == "string" and mobile_ip ~= "" then
        ip_addr = mobile_ip
    else
        -- 方式2: 使用 socket.localIP() (更可靠)
        local ok12, socket_ip = pcall(function()
            if socket and socket.localIP then
                return socket.localIP()
            end
            return nil
        end)
        if ok12 and socket_ip and type(socket_ip) == "string" and socket_ip ~= "" then
            ip_addr = socket_ip
        end
    end
    
    status.ip = ip_addr
    
    -- 内存信息(如果支持)
    local ok12, lua_mem = pcall(function()
        if rtos.meminfo and type(rtos.meminfo) == "function" then
            return rtos.meminfo()
        end
        return nil
    end)
    status.lua_mem = (ok12 and lua_mem and type(lua_mem) == "number") and lua_mem or 0
    
    local ok13, sys_mem = pcall(function()
        if rtos.meminfo and type(rtos.meminfo) == "function" then
            return rtos.meminfo("sys")
        end
        return nil
    end)
    status.sys_mem = (ok13 and sys_mem and type(sys_mem) == "number") and sys_mem or 0
    
    return status
end





-- 打印网络状态(分类完整版)
local function print_network_status()
    local ok, st = pcall(get_enhanced_network_status)
    if not ok or not st then
        log.error("mobile", "获取网络状态失败")
        return
    end
    
    log.info("mobile", "========== 网络状态详情 ==========")
    
    -- 1. 设备信息
    log.info("mobile", "--- [1] 设备信息 ---")
    if st.imei and type(st.imei) == "string" and st.imei ~= "N/A" then
        log.info("mobile", "IMEI:", st.imei)
    end
    if st.sn and type(st.sn) == "string" and st.sn ~= "N/A" then
        log.info("mobile", "SN:", st.sn)
    end
    if st.muid and type(st.muid) == "string" and st.muid ~= "N/A" then
        log.info("mobile", "MUID:", st.muid)
    end
    if st.fwver and type(st.fwver) == "string" and st.fwver ~= "N/A" then
        log.info("mobile", "固件版本:", st.fwver)
    end
    
    -- 2. SIM卡信息
    log.info("mobile", "--- [2] SIM卡信息 ---")
    log.info("mobile", "SIM卡就绪:", st.sim_ready and "是" or "否")
    if st.simid and type(st.simid) == "number" then
        log.info("mobile", "当前SIM卡槽:", st.simid)
    end
    log.info("mobile", "IMSI:", type(st.imsi) == "string" and st.imsi or "N/A")
    log.info("mobile", "ICCID:", type(st.iccid) == "string" and st.iccid or "N/A")
    if st.number then
        log.info("mobile", "手机号:", st.number)
    end
    if st.operator_info and type(st.operator_info) == "table" then
        log.info("mobile", "运营商:", st.operator_info.name or "未知")
    end
    
    -- 3. 网络注册状态
    log.info("mobile", "--- [3] 网络注册状态 ---")
    if st.reg_status_desc and type(st.reg_status_desc) == "string" then
        log.info("mobile", "注册状态:", st.reg_status_desc)
        if st.reg_status and type(st.reg_status) == "number" then
            log.info("mobile", "状态码:", st.reg_status)
        end
    else
        log.info("mobile", "注册状态:", "未知")
    end
    
    -- 4. 信号质量
    log.info("mobile", "--- [4] 信号质量 ---")
    if st.csq and type(st.csq) == "number" then
        local csq_quality = ""
        if st.csq >= 25 then csq_quality = "(优秀)"
        elseif st.csq >= 20 then csq_quality = "(良好)"
        elseif st.csq >= 15 then csq_quality = "(中等)"
        elseif st.csq >= 10 then csq_quality = "(较差)"
        else csq_quality = "(很差或无效)"
        end
        log.info("mobile", "CSQ:", st.csq, csq_quality)
    end
    if st.signal and type(st.signal) == "number" then
        local rssi_quality = ""
        if st.signal >= -65 then rssi_quality = "(优秀)"
        elseif st.signal >= -75 then rssi_quality = "(良好)"
        elseif st.signal >= -85 then rssi_quality = "(中等)"
        elseif st.signal >= -95 then rssi_quality = "(较差)"
        else rssi_quality = "(很差)"
        end
        log.info("mobile", "RSSI:", st.signal, "dBm", rssi_quality)
    end
    if st.rsrp and type(st.rsrp) == "number" and st.rsrp ~= 0 then
        local rsrp_quality = ""
        if st.rsrp >= -85 then rsrp_quality = "(优秀)"
        elseif st.rsrp >= -95 then rsrp_quality = "(良好)"
        elseif st.rsrp >= -105 then rsrp_quality = "(中等)"
        elseif st.rsrp >= -115 then rsrp_quality = "(较差)"
        else rsrp_quality = "(很差)"
        end
        log.info("mobile", "RSRP:", st.rsrp, "dBm", rsrp_quality)
    end
    if st.rsrq and type(st.rsrq) == "number" and st.rsrq ~= 0 then
        local rsrq_quality = ""
        if st.rsrq >= -7 then rsrq_quality = "(优秀)"
        elseif st.rsrq >= -10 then rsrq_quality = "(良好)"
        elseif st.rsrq >= -13 then rsrq_quality = "(中等)"
        elseif st.rsrq >= -16 then rsrq_quality = "(较差)"
        else rsrq_quality = "(很差)"
        end
        log.info("mobile", "RSRQ:", st.rsrq, "dB", rsrq_quality)
    end
    if st.snr and type(st.snr) == "number" and st.snr ~= 0 then
        local snr_quality = ""
        if st.snr >= 20 then snr_quality = "(优秀)"
        elseif st.snr >= 15 then snr_quality = "(良好)"
        elseif st.snr >= 10 then snr_quality = "(中等)"
        elseif st.snr >= 5 then snr_quality = "(较差)"
        else snr_quality = "(很差)"
        end
        log.info("mobile", "SNR:", st.snr, "dB", snr_quality)
    end
    
    -- 5. 服务小区信息
    local has_cell_info = false
    log.info("mobile", "--- [5] 服务小区信息 ---")
    if st.scell and type(st.scell) == "table" then
        has_cell_info = true
        if st.scell.mcc and st.scell.mnc then
            log.info("mobile", "MCC/MNC:", string.format("%d/%d", st.scell.mcc, st.scell.mnc))
        end
        if st.scell.pci then
            log.info("mobile", "PCI:", st.scell.pci)
        end
        if st.scell.earfcn then
            log.info("mobile", "EARFCN:", st.scell.earfcn)
        end
        if st.scell.cid or st.scell.eci then
            log.info("mobile", "Cell ID:", st.scell.cid or st.scell.eci)
        end
    else
        if st.eci and type(st.eci) == "number" then
            has_cell_info = true
            log.info("mobile", "ECI:", string.format("0x%08X", st.eci))
        end
        if st.tac and type(st.tac) == "number" then
            has_cell_info = true
            log.info("mobile", "TAC:", st.tac)
        end
        if st.enbid and type(st.enbid) == "number" then
            has_cell_info = true
            log.info("mobile", "eNBID:", st.enbid)
        end
    end
    if not has_cell_info then
        log.info("mobile", "服务小区信息:", "未获取到")
    end
    
    -- 6. 数据连接信息
    log.info("mobile", "--- [6] 数据连接信息 ---")
    if st.apn and type(st.apn) == "string" and st.apn ~= "N/A" then
        log.info("mobile", "APN:", st.apn)
    end
    if st.ip and type(st.ip) == "string" and st.ip ~= "N/A" then
        log.info("mobile", "IP地址:", st.ip)
    end
    if st.sync_time_enabled ~= nil then
        log.info("mobile", "基站时间同步:", st.sync_time_enabled and "开启" or "关闭")
    end
    if st.data_traffic and type(st.data_traffic) == "table" then
        log.info("mobile", "数据流量:")
        log.info("mobile", "  上行:", string.format("%.2f GB", st.data_traffic.uplink_total_bytes / (1024*1024*1024)))
        log.info("mobile", "  下行:", string.format("%.2f GB", st.data_traffic.downlink_total_bytes / (1024*1024*1024)))
    end
    
    -- 7. 邻近小区信息
    if st.cell_info and type(st.cell_info) == "table" and #st.cell_info > 0 then
        log.info("mobile", "--- [7] 邻近小区信息 ---")
        log.info("mobile", "发现小区数:", #st.cell_info)
        -- 打印前3个小区简要信息
        for i = 1, math.min(3, #st.cell_info) do
            local cell = st.cell_info[i]
            if cell then
                local info = string.format("小区%d: PCI=%s EARFCN=%s RSRP=%s dBm",
                    i,
                    cell.pci or "N/A",
                    cell.earfcn or "N/A",
                    cell.rsrp or "N/A"
                )
                log.info("mobile", info)
            end
        end
        if #st.cell_info > 3 then
            log.info("mobile", "... 还有", (#st.cell_info - 3), "个小区未显示")
        end
        -- 完整的基站信息可展开查看
        log.info("mobile", "完整基站信息(JSON):", json.encode(st.cell_info))
    end
    
    -- 8. 频段信息
    if mobile.getBand and zbuff then
        local band_buffer = zbuff.create(40)
        local ok = pcall(function() return mobile.getBand(band_buffer) end)
        if ok and band_buffer:used() > 0 then
            log.info("mobile", "--- [8] 频段信息 ---")
            local bands = {}
            for i = 0, band_buffer:used() - 1 do
                local band = band_buffer:read(i, 1)
                if band and band ~= "" and band ~= 0 then
                    bands[#bands + 1] = tostring(band)
                end
            end
            if #bands > 0 then
                log.info("mobile", "Band:", table.concat(bands, ","))
            else
                log.info("mobile", "Band:", "未获取到有效频段")
            end
        end
    end
    
    -- 9. 内存信息
    if st.lua_mem and type(st.lua_mem) == "number" and st.sys_mem and type(st.sys_mem) == "number" then
        log.info("mobile", "--- [9] 系统信息 ---")
        log.info("mobile", "Lua内存:", string.format("%d KB", st.lua_mem))
        log.info("mobile", "系统内存:", string.format("%d KB", st.sys_mem))
    end
    
    log.info("mobile", "========== 网络状态结束 ==========")
end

return {
    get_network_status = get_enhanced_network_status,
    print_network_status = print_network_status,
    detect_operator = detect_operator
}