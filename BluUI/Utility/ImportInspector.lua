local _, BUI = ...

local ImportInspector = {}
BUI.ImportInspector = ImportInspector

local function FormatValue(value)
	if type(value) == 'string' then return '"' .. value .. '"' end
	if type(value) == 'number' and value ~= math.floor(value) then return ('%.4g'):format(value) end
	return tostring(value)
end

local function AddLines(lines, path, value)
	if type(value) ~= 'table' then
		table.insert(lines, path .. ' = ' .. FormatValue(value))
		return
	end
	if not next(value) then
		table.insert(lines, path .. ' = {}')
		return
	end
	for key, child in pairs(value) do
		local childPath = type(key) == 'number' and path .. '[' .. key .. ']' or path .. '.' .. key
		AddLines(lines, childPath, child)
	end
end

local function AddKeys(output, color, keys)
	for _, key in ipairs(keys) do table.insert(output, '  ' .. color .. '-|r ' .. key) end
	table.insert(output, '')
end

function ImportInspector.Inspect(importString)
	if strtrim(importString) == '' then return nil, 'Paste an export string first.' end
	local data, problem = BUI.ExportImport.DecodeImportString(importString)
	if not data then return nil, problem end

	local lines = {}
	for section, value in pairs(data) do
		if type(section) == 'string' and not section:match('^_') then AddLines(lines, section, value) end
	end
	table.sort(lines)

	local unknown, deprecated = BUI.ExportImport.ClassifyData(data)
	local output = {
		('Profile: %s    Version: %s'):format(tostring(data._profileName or '?'), tostring(data._version or '?')),
		('Settings: %d    Unknown to this version: %d    Deprecated: %d'):format(#lines, #unknown, #deprecated),
		'',
	}
	if #unknown > 0 then
		table.insert(output, '|cffffaa00Unrecognised keys:|r')
		AddKeys(output, '|cffffaa00', unknown)
	else
		table.insert(output, '|cff00cc66All keys recognised.|r')
		table.insert(output, '')
	end
	if #deprecated > 0 then
		table.insert(output, '|cffff4444Deprecated:|r ' .. #deprecated)
		AddKeys(output, '|cffff4444', deprecated)
	end

	table.insert(output, '|cff888888All settings:|r')
	-- somebody made this string by hand
	if #lines == 0 then table.insert(output, '(all defaults)') end
	tAppendAll(output, lines)
	return table.concat(output, '\n')
end
