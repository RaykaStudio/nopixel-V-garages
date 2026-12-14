Garages = { list = {}, ready = false }

local function decode(value, fallback)
    if type(value) ~= 'string' or value == '' then return fallback end
    local ok, out = pcall(json.decode, value)
    if ok and out ~= nil then return out end
    return fallback
end

Garages.Decode = decode

local function shape(row)
    return {
        id = tonumber(row.id),
        name = row.name,
        kind = row.kind,
        access = row.access,
        jobs = decode(row.jobs, {}),
        blip = row.blip == 1 or row.blip == true,
        kiosk = decode(row.kiosk, nil),
        spaces = decode(row.spaces, {}),
        fleet = decode(row.fleet, {}),
        fee = tonumber(row.fee) or Config.ImpoundFee,
    }
end

function Garages.Load()
    local list = {}
    for _, row in ipairs(MySQL.query.await('SELECT * FROM gtadev_garages ORDER BY id') or {}) do
        local garage = shape(row)
        list[garage.id] = garage
    end
    Garages.list = list
    return list
end

function Garages.Insert(g)
    return MySQL.insert.await('INSERT INTO gtadev_garages (name, kind, access, jobs, blip, kiosk, spaces, fleet, fee) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        g.name, g.kind, g.access, json.encode(g.jobs or {}), g.blip and 1 or 0,
        g.kiosk and json.encode(g.kiosk) or nil, json.encode(g.spaces or {}), json.encode(g.fleet or {}), g.fee or Config.ImpoundFee,
    })
end

function Garages.Update(id, g)
    return MySQL.update.await('UPDATE gtadev_garages SET name = ?, kind = ?, access = ?, jobs = ?, blip = ?, kiosk = ?, spaces = ?, fleet = ?, fee = ? WHERE id = ?', {
        g.name, g.kind, g.access, json.encode(g.jobs or {}), g.blip and 1 or 0,
        g.kiosk and json.encode(g.kiosk) or nil, json.encode(g.spaces or {}), json.encode(g.fleet or {}), g.fee or Config.ImpoundFee, id,
    })
end

CreateThread(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `gtadev_garages` (
            `id` INT NOT NULL AUTO_INCREMENT,
            `name` VARCHAR(64) NOT NULL,
            `kind` VARCHAR(8) NOT NULL DEFAULT 'car',
            `access` VARCHAR(8) NOT NULL DEFAULT 'public',
            `jobs` LONGTEXT NULL,
            `blip` TINYINT(1) NOT NULL DEFAULT 1,
            `kiosk` LONGTEXT NULL,
            `spaces` LONGTEXT NULL,
            `fleet` LONGTEXT NULL,
            `fee` INT NOT NULL DEFAULT 500,
            `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `gtadev_garage_fleet` (
            `plate` VARCHAR(12) NOT NULL,
            `garage` INT NOT NULL,
            `model` VARCHAR(64) NOT NULL,
            `job` VARCHAR(64) NULL,
            `out_by` VARCHAR(64) NOT NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`plate`),
            KEY `out_by` (`out_by`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await('DELETE FROM gtadev_garage_fleet')

    if (MySQL.scalar.await('SELECT COUNT(*) FROM gtadev_garages') or 0) == 0 then
        for _, garage in ipairs(Config.Seed) do
            garage.fee = garage.fee or Config.ImpoundFee
            Garages.Insert(garage)
        end
    end

    Garages.Load()
    Garages.ready = true
    TriggerEvent('garages:server:ready')
end)
