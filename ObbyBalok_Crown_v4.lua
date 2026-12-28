-- OBBY BALOK SUSUN DI LANGIT: 2 WORLD x 25 CHECKPOINT + SENJATA
-- + LOBBY & MODE CROWN. Taruh sebagai satu-satunya Script di ServerScriptService, lalu tekan Play.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")

---------------------------------------------------------------- PENGATURAN
local TINGGI = 500
local STAGE_PER_WORLD = 25
local TES_CHECKPOINT = 1   -- untuk tes: 26 = finish World 1, 27 = awal World 2. Kembalikan ke 1 sebelum publish!
local LOMPAT_NORMAL, LARI_NORMAL = 7.2, 16

-- ID Game Pass senjata dikonfigurasi pada bagian SENJATA di bawah.

-- TOKO CROWN: isi id dari Creator Hub. Harga di Creator Hub HARUS sama dengan "harga" di sini.
-- skip, skipMap, pilih = Developer Product; aura = Game Pass.
local PRODUK = {
	skip    = { id = 0, harga = 5,  nama = "Skip 1 Tantangan" },
	skipMap = { id = 0, harga = 50, nama = "Skip 1 Map" },
	pilih   = { id = 0, harga = 20, nama = "Pilih Map Parkour" },
}
local PASS_AURA = { id = 0, harga = 200, nama = "Aura + Emote Podium" }
local LAMA_BERTAHAN = 75      -- detik bertahan setelah 10 tantangan selesai
local MAKS_SKIP_PER_MAP = 3   -- agar Skip Tantangan tidak bisa melewati seluruh map
local TES_MAP = nil           -- untuk tes di Studio: 1..10 memaksa map tertentu. Kembalikan ke nil.

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local MERAH, PUTIH, KUNING = rgb(196, 40, 28), rgb(242, 243, 243), rgb(245, 205, 48)
local BIRU, HIJAU, PINK = rgb(13, 105, 172), rgb(75, 151, 75), rgb(255, 102, 204)

local WORLDS = {
	{ nama = "World 1", x = 0, hadiah = "Pisau", langit = rgb(115, 160, 200), pad = rgb(196, 40, 28),
		warna = { BIRU, KUNING, HIJAU, rgb(218, 133, 65), rgb(140, 80, 180), PINK } },
	{ nama = "World 2", x = 2000, hadiah = "Bom", langit = rgb(80, 115, 165), pad = rgb(140, 80, 180),
		warna = { rgb(180, 240, 255), PINK, rgb(170, 255, 170), PUTIH, rgb(200, 170, 255), KUNING } },
}
local ORANYE, UNGU = rgb(218, 133, 65), rgb(140, 80, 180)

---------------------------------------------------------------- PERSIAPAN
for _, nama in ipairs({ "Baseplate", "SpawnLocation" }) do
	local o = workspace:FindFirstChild(nama)
	if o then o:Destroy() end
end
Lighting.ClockTime = 14
Lighting.Ambient = rgb(120, 120, 130)
Lighting.OutdoorAmbient = rgb(130, 130, 140)
Lighting.Brightness = 1.5

local map = Instance.new("Folder")
map.Name = "ObbyBalok"
map.Parent = workspace

local acak = Random.new(2026)
local checkpoints = {}            -- semua checkpoint dari kedua world
local animasi, hazards, zones, portals = {}, {}, {}, {}
local progress = {}               -- [player] = nomor checkpoint
local siap = {}                   -- [player] = karakter yang sudah dipindah ke checkpoint
local diObby = {}                 -- [player] = true kalau sedang main obby checkpoint
local X, z, top, W = 0, 0, TINGGI, WORLDS[1]

---------------------------------------------------------------- BALOK BERSTUD
local function brick(pos, size, color, dinamis)
	local base = Instance.new("Part")
	base.Size, base.Position, base.Color = size, pos, color
	base.Anchored = true
	base.Material = Enum.Material.SmoothPlastic
	base.TopSurface, base.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	base.Parent = map

	local step = size.X * size.Z > 150 and 4 or 2  -- stud lebih jarang di balok besar (hemat part)
	local nx = math.max(1, math.floor(size.X / step))
	local nz = math.max(1, math.floor(size.Z / step))
	local jx, jz = size.X / nx, size.Z / nz        -- jarak antar stud, dibagi rata
	local d = math.min(1.2, jx * 0.6, jz * 0.6)    -- diameter stud
	for ix = 1, nx do
		for iz = 1, nz do
			local dx = -size.X / 2 + (ix - 0.5) * jx
			local dz = -size.Z / 2 + (iz - 0.5) * jz
			local s = Instance.new("Part")
			s.Shape = Enum.PartType.Cylinder
			s.Size = Vector3.new(0.4, d, d)
			s.CFrame = CFrame.new(pos + Vector3.new(dx, size.Y / 2 + 0.2, dz)) * CFrame.Angles(0, 0, math.pi / 2)
			s.Color, s.Material = color, Enum.Material.SmoothPlastic
			s.CanCollide, s.CanTouch, s.CanQuery, s.Massless, s.CastShadow = false, false, false, true, false
			s.Anchored = not dinamis
			s.Parent = base
			if dinamis then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = base, s, s
			end
		end
	end
	if dinamis then base.Anchored = false end
	return base
end

local function transparan(p, nilai)
	p.Transparency = nilai
	for _, s in ipairs(p:GetChildren()) do
		if s:IsA("BasePart") then s.Transparency = nilai end
	end
end

local function mematikan(p)
	p.Touched:Connect(function(hit)
		local hum = hit.Parent:FindFirstChildOfClass("Humanoid")
		if hum then hum.Health = 0 end
	end)
end

-- balok berikutnya: celah = jarak lompat, geser = kiri/kanan
local function lanjut(celah, size, color, geser, dinamis)
	z += celah
	local p = brick(Vector3.new(X + (geser or 0), top - size.Y / 2, z + size.Z / 2), size, color, dinamis)
	z += size.Z
	return p
end

local function warna(i) return W.warna[(i - 1) % #W.warna + 1] end
local function selang(i, n) return i % 2 == 0 and n or -n end

---------------------------------------------------------------- ALAT BANTU TANTANGAN
-- balok dengan permukaan atas di ketinggian y
local function blok(dx, y, zt, sx, sz, color, tebal)
	tebal = tebal or 2
	return brick(Vector3.new(X + dx, y - tebal / 2, zt), Vector3.new(sx, tebal, sz), color)
end

local function polos(size, pos, color, material)
	local p = Instance.new("Part")
	p.Size, p.Position, p.Color = size, pos, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.Parent = map
	return p
end

-- deretan lompatan sederhana
local function deret(n, celah, sx, sz, geser, naik)
	for i = 1, n do
		top += naik or 0
		lanjut(celah, Vector3.new(sx, 2, sz), warna(i), geser and selang(i, geser) or 0)
	end
end

-- gerakkan balok (untuk rintangan, bukan untuk dinaiki)
local function gerak(p, f)
	local asal = p.Position
	table.insert(animasi, function(t)
		local d = asal + f(t) - p.Position
		p.Position += d
		for _, s in ipairs(p:GetChildren()) do
			if s:IsA("BasePart") then s.Position += d end
		end
	end)
	return p
end

local function bahaya(p)
	table.insert(hazards, p)
	return p
end

-- balok yang bisa dinaiki sambil bergerak (pakai fisika)
local function kendaraan(celah, size, color, f)
	local p = lanjut(celah, size, color, 0, true)
	local asal = p.Position
	local att = Instance.new("Attachment")
	att.Parent = p
	local ap = Instance.new("AlignPosition")
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att
	ap.MaxForce, ap.MaxVelocity, ap.Responsiveness = 1e9, 100, 50
	ap.Position = asal
	ap.Parent = p
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque, ao.Responsiveness = 1e9, 100
	ao.CFrame = CFrame.identity
	ao.Parent = p
	p:SetNetworkOwner(nil)
	table.insert(animasi, function(t) ap.Position = asal + f(t) end)
	return p
end

local function padat(p, ada, samar)
	if p.CanCollide == ada then return end
	transparan(p, ada and 0 or (samar or 0.85))
	p.CanCollide = ada
end

local function sentuh(p, f)
	p.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player then f(player, hit.Parent) end
	end)
end

local function zona(p, lompat, lari, lebih)  -- lebih = efek tetap terbawa saat melompat keluar
	table.insert(zones, { part = p, lompat = lompat, lari = lari, lebih = lebih or 1 })
end

local function lantai(panjang, lebar, color)
	return lanjut(3, Vector3.new(lebar or 10, 2, panjang), color or PUTIH)
end

---------------------------------------------------------------- 25 TANTANGAN WORLD 1
local T1 = {
	function() deret(5, 4.5, 4, 4, 3) end,                       -- lompat
	function() deret(5, 3, 6, 4, nil, 3) end,                    -- tangga naik
	function() lanjut(3, Vector3.new(2, 2, 40), HIJAU) end,      -- jembatan sempit
	function()                                                   -- lantai lava
		local a = z + 3
		lantai(44)
		for i = 1, 3 do mematikan(blok(0, top + 1.2, a + i * 11, 10, 2, MERAH, 1.2)) end
	end,
	function()                                                   -- balok bergerak
		for i = 1, 3 do
			kendaraan(4, Vector3.new(8, 2, 8), warna(i), function(t) return Vector3.new(math.sin(t + i) * 6, 0, 0) end)
		end
	end,
	function()                                                   -- balok menghilang
		for i = 1, 5 do
			local p = lanjut(4, Vector3.new(6, 2, 6), warna(i), selang(i, 2))
			local sibuk = false
			sentuh(p, function()
				if sibuk then return end
				sibuk = true
				transparan(p, 0.4)
				task.wait(0.9)
				padat(p, false)
				task.wait(3)
				padat(p, true)
				sibuk = false
			end)
		end
	end,
	function()                                                   -- palang berputar
		local c = z + 17
		lanjut(3, Vector3.new(28, 2, 28), HIJAU)
		local b = bahaya(polos(Vector3.new(26, 1, 2), Vector3.new(X, top + 1.5, c), MERAH))
		local y, x = top, X
		table.insert(animasi, function(t) b.CFrame = CFrame.new(x, y + 1.5, c) * CFrame.Angles(0, t * 1.3, 0) end)
	end,
	function() deret(7, 3, 4, 4, 3.5, 2) end,                    -- zigzag menanjak
	function()                                                   -- panjat
		lanjut(3, Vector3.new(8, 2, 8), BIRU)
		local t = Instance.new("TrussPart")
		t.Size, t.Position = Vector3.new(2, 14, 2), Vector3.new(X, top + 6, z + 1)
		t.Anchored, t.Color, t.Parent = true, KUNING, map
		z += 2
		top += 12
		lanjut(0, Vector3.new(8, 2, 8), KUNING)
	end,
	function()                                                   -- kaca palsu
		for _ = 1, 4 do
			z += 3.5
			local asli = acak:NextInteger(1, 2)
			for sisi = 1, 2 do
				local p = blok(sisi == 1 and -4 or 4, top, z + 3, 6, 6, rgb(200, 235, 255), 1)
				transparan(p, 0.35)
				p.CanCollide = sisi == asli
				if sisi ~= asli then transparan(p, 0.55) end  -- petunjuk: yang palsu lebih bening
			end
			z += 6
		end
	end,
	function() deret(5, 4.5, 6, 6, 2, -3) end,                   -- tangga turun
	function()                                                   -- jembatan berbelok
		lanjut(3, Vector3.new(2, 2, 8), KUNING)
		for i, dx in ipairs({ 8, -8, 8 }) do
			local dari = i == 1 and 0 or -dx
			blok((dari + dx) / 2, top, z + 1, math.abs(dx - dari) + 2, 2, warna(i))
			z += 2
			lanjut(0, Vector3.new(2, 2, 8), warna(i + 1), dx)
		end
		blok(4, top, z + 1, 10, 2, KUNING)
		z += 2
	end,
	function() deret(6, 4, 2, 2, 1.5) end,                       -- tiang kecil
	function()                                                   -- lift naik turun
		kendaraan(3, Vector3.new(10, 2, 10), ORANYE, function(t) return Vector3.new(0, (math.sin(t * 0.8) + 1) * 8, 0) end)
		top += 15
		lanjut(3, Vector3.new(10, 2, 8), BIRU)
	end,
	function()                                                   -- balok maju mundur
		z += 2
		for i = 1, 3 do
			kendaraan(6, Vector3.new(8, 2, 8), warna(i), function(t) return Vector3.new(0, 0, math.sin(t + i * 2) * 3.5) end)
		end
		z += 4
	end,
	function()                                                   -- labirin tembok
		local a = z + 3
		lantai(50, 16)
		for i = 1, 4 do blok(selang(i, 2.5), top + 10, a + i * 10, 11, 2, warna(i), 10) end
	end,
	function()                                                   -- balok kedip
		for i = 1, 4 do
			local p = lanjut(4, Vector3.new(6, 2, 6), warna(i))
			table.insert(animasi, function(t) padat(p, (t + i * 0.8) % 3.5 < 2.5) end)
		end
	end,
	function()                                                   -- penghancur
		local a = z + 3
		lantai(38, 8)
		local y = top
		for i = 1, 3 do
			local p = bahaya(blok(0, y + 4, a + i * 10, 8, 4, MERAH, 4))
			gerak(p, function(t) return Vector3.new(0, (math.sin(t * 1.5 + i * 2) + 1) * 5, 0) end)
		end
	end,
	function()                                                   -- spiral
		local c, y = z + 12, top
		for i = 0, 12 do
			local a = i * math.pi / 4
			blok(math.sin(a) * 8, y + i * 2, c - math.cos(a) * 8, 4, 4, warna(i + 1))
		end
		top = y + 24
		z = c + 10
	end,
	function()                                                   -- penyapu
		local a = z + 3
		lantai(40, 16)
		for i = 1, 3 do
			local p = bahaya(blok(0, top + 2, a + i * 10, 4, 2, MERAH, 2))
			gerak(p, function(t) return Vector3.new(math.sin(t * 2 + i * 2) * 6, 0, 0) end)
		end
	end,
	function()                                                   -- super lompat
		for i = 1, 3 do
			zona(lanjut(4, Vector3.new(8, 2, 8), PINK), 18)
			top += 9
			lanjut(3, Vector3.new(8, 2, 8), warna(i))
			top -= 9
		end
	end,
	function()                                                   -- titian meliuk
		z += 3
		for i = 0, 22 do
			blok(math.sin(i / 3) * 5, top, z + 1, 2, 2, warna(i + 1))
			z += 2
		end
	end,
	function()                                                   -- laser berkedip
		local a = z + 3
		lantai(46)
		for i = 1, 4 do
			local p = bahaya(polos(Vector3.new(10, 6, 0.4), Vector3.new(X, top + 3, a + i * 9), MERAH, Enum.Material.Neon))
			p.CanCollide = false
			table.insert(animasi, function(t)
				local nyala = (t + i * 0.7) % 3 < 1.4
				p.Transparency = nyala and 0.3 or 1
				p:SetAttribute("Mati", not nyala)
			end)
		end
	end,
	function()                                                   -- bola menggelinding
		local a = z + 3
		lantai(50, 14)
		for i = 1, 3 do
			local p = bahaya(polos(Vector3.new(4, 4, 4), Vector3.new(X + (i - 2) * 4.5, top + 2, a + 46), MERAH))
			p.Shape, p.CanCollide = Enum.PartType.Ball, false
			gerak(p, function(t) return Vector3.new(0, 0, -((t * 14 + i * 14) % 42)) end)
		end
	end,
	function()                                                   -- tombol jembatan
		local tombol = lanjut(3, Vector3.new(8, 2, 8), KUNING)
		local p = lanjut(1, Vector3.new(6, 2, 36), BIRU)
		padat(p, false)
		local aktif = false  -- tombol kuning memunculkan jembatan 6 detik
		sentuh(tombol, function()
			if aktif then return end
			aktif = true
			padat(p, true)
			task.wait(6)
			padat(p, false)
			aktif = false
		end)
	end,
}

---------------------------------------------------------------- 25 TANTANGAN WORLD 2
local T2 = {
	function()                                                   -- lantai es
		for i = 1, 3 do
			local p = lanjut(4.5, Vector3.new(6, 2, 14), rgb(160, 230, 255), selang(i, 2))
			p.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0, 0, 100, 1)
		end
	end,
	function()                                                   -- konveyor mundur
		for i = 1, 2 do
			lanjut(4, Vector3.new(6, 2, 24), warna(i)).AssemblyLinearVelocity = Vector3.new(0, 0, -9)
		end
	end,
	function()                                                   -- konveyor menyamping
		for i = 1, 3 do
			lanjut(4, Vector3.new(12, 2, 14), warna(i)).AssemblyLinearVelocity = Vector3.new(selang(i, 9), 0, 0)
		end
	end,
	function()                                                   -- lumpur
		local a = z + 3
		local p = lantai(40, 10, rgb(120, 85, 60))
		zona(p, nil, 7)
		for i = 1, 3 do mematikan(blok(0, top + 0.8, a + i * 10, 10, 1, MERAH, 0.8)) end
	end,
	function()                                                   -- balok tenggelam
		for i = 1, 5 do
			local p = lanjut(4, Vector3.new(6, 2, 6), warna(i), selang(i, 2))
			local turun = 0
			gerak(p, function()
				local diinjak = false
				for _, player in ipairs(Players:GetPlayers()) do
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root then
						local d = root.Position - p.Position
						if math.abs(d.X) < 3.5 and math.abs(d.Z) < 3.5 and d.Y > 0 and d.Y < 5 then diinjak = true end
					end
				end
				turun = math.clamp(turun + (diinjak and 0.06 or -0.1), 0, 12)
				return Vector3.new(0, -turun, 0)
			end)
		end
	end,
	function()                                                   -- palu ayun
		local a = z + 3
		lantai(40, 6)
		local y = top
		for i = 1, 3 do
			local p = bahaya(polos(Vector3.new(4, 4, 3), Vector3.new(X, y + 3, a + i * 10), MERAH))
			p.CanCollide = false
			gerak(p, function(t)
				local s = math.sin(t * 1.8 + i * 2)
				return Vector3.new(s * 10, s * s * 4, 0)
			end)
		end
	end,
	function()                                                   -- kincir tegak
		local a = z + 3
		lantai(36, 10)
		local y = top
		for i = 1, 2 do
			local pusat = Vector3.new(X, y + 7, a + i * 12)
			local p = bahaya(polos(Vector3.new(14, 2, 1), pusat, MERAH))
			p.CanCollide = false
			table.insert(animasi, function(t) p.CFrame = CFrame.new(pusat) * CFrame.Angles(0, 0, t * 1.4 + i) end)
		end
	end,
	function()                                                   -- pintu geser
		local a = z + 3
		lantai(40, 8)
		for i = 1, 3 do
			local p = blok(0, top + 10, a + i * 10, 8, 2, warna(i), 10)
			gerak(p, function(t) return Vector3.new((math.sin(t * 1.3 + i * 2) + 1) * 4, 0, 0) end)
		end
	end,
	function()                                                   -- tebak pintu
		local a = z + 3
		lantai(36, 18)
		for i = 1, 3 do
			local benar = acak:NextInteger(1, 3)
			for k = 1, 3 do
				local p = blok((k - 2) * 6, top + 10, a + i * 10, 6, 2, warna(i), 10)
				p.CanCollide = k ~= benar
			end
		end
	end,
	function()                                                   -- balok berputar keliling
		z += 2
		for i = 1, 2 do
			kendaraan(8, Vector3.new(6, 2, 6), warna(i), function(t)
				local a = t * 0.9 + i * math.pi
				return Vector3.new(math.cos(a) * 5, 0, math.sin(a) * 5)
			end)
			z += 2
		end
		z += 4
	end,
	function()                                                   -- labirin ubin rapuh
		local jalur = 2
		z += 3
		for _ = 1, 7 do
			local baru = math.clamp(jalur + acak:NextInteger(-1, 1), 1, 4)
			for k = 1, 4 do
				local p = blok((k - 2.5) * 5, top, z + 2.5, 5, 5, warna(k))
				p.CanCollide = k == jalur or k == baru
				if not p.CanCollide then transparan(p, 0.3) end  -- petunjuk samar
			end
			jalur = baru
			z += 5
		end
	end,
	function()                                                   -- lantai disko
		z += 3
		for i = 1, 7 do
			local p = blok(0, top, z + 2.5, 10, 5, warna(i))
			local asli = p.Color
			local sensor = bahaya(polos(Vector3.new(10, 2, 5), p.Position + Vector3.new(0, 2, 0), MERAH))
			sensor.Transparency, sensor.CanCollide = 1, false
			table.insert(animasi, function(t)
				local fase = (t + i % 2 * 2) % 4
				p.Color = fase < 0.6 and ORANYE or (fase < 1.6 and MERAH or asli)
				sensor:SetAttribute("Mati", not (fase >= 0.6 and fase < 1.6))
			end)
			z += 5
		end
	end,
	function()                                                   -- balok hantu
		for i = 1, 5 do
			transparan(lanjut(4, Vector3.new(6, 2, 6), PUTIH, selang(i, 2.5)), 0.93)
		end
	end,
	function()                                                   -- terjun
		for i = 1, 3 do
			top -= 7
			lanjut(6, Vector3.new(6, 2, 6), warna(i), selang(i, 5))
		end
	end,
	function()                                                   -- feri panjang
		z += 3
		local awal = z
		kendaraan(0, Vector3.new(10, 2, 10), UNGU, function(t) return Vector3.new(0, 0, (1 - math.cos(t * 0.6)) * 20) end)
		z = awal + 50
	end,
	function()                                                   -- piston
		for i = 1, 5 do
			kendaraan(4, Vector3.new(6, 2, 6), warna(i), function(t) return Vector3.new(0, math.sin(t * 1.5 + i * 1.5) * 2, 0) end)
		end
	end,
	function()                                                   -- gergaji keliling
		local a = z + 3
		lantai(44, 14)
		for i = 1, 3 do
			local p = bahaya(polos(Vector3.new(3, 1.5, 3), Vector3.new(X, top + 0.8, a + i * 11), MERAH, Enum.Material.Metal))
			p.CanCollide = false
			gerak(p, function(t) return Vector3.new(math.cos(t * 2 + i) * 5, 0, math.sin(t * 2 + i) * 3) end)
		end
	end,
	function()                                                   -- laser naik turun
		local a = z + 3
		lantai(36)
		local y = top
		for i = 1, 3 do
			local p = bahaya(polos(Vector3.new(10, 0.6, 0.6), Vector3.new(X, y + 1, a + i * 9), MERAH, Enum.Material.Neon))
			p.CanCollide = false
			gerak(p, function(t) return Vector3.new(0, (math.sin(t * 1.4 + i * 2) + 1) * 4.5, 0) end)
		end
	end,
	function()                                                   -- titian berpagar
		local a = z + 3
		lantai(40, 2, KUNING)
		for i = 1, 5 do blok(0, top + 2.5, a + i * 6.5, 4, 1, UNGU, 2.5) end
	end,
	function()                                                   -- gravitasi bulan
		zona(lanjut(3, Vector3.new(10, 2, 10), rgb(160, 160, 180)), 28)
		for _ = 1, 3 do
			zona(lanjut(12, Vector3.new(8, 2, 8), rgb(200, 200, 210)), 28)
		end
		z += 6
	end,
	function()                                                   -- lari turbo
		for _ = 1, 2 do
			zona(lanjut(3, Vector3.new(8, 2, 24), ORANYE), nil, 34, 12)
			z += 9
		end
	end,
	function()                                                   -- hujan meteor
		local a = z + 3
		lantai(46, 12)
		local y = top
		for i = 1, 6 do
			local p = bahaya(polos(Vector3.new(4, 4, 4), Vector3.new(X + selang(i, 3), y + 30, a + i * 6.5), ORANYE, Enum.Material.Neon))
			p.Shape, p.CanCollide = Enum.PartType.Ball, false
			gerak(p, function(t) return Vector3.new(0, -((t * 16 + i * 11) % 30), 0) end)
		end
	end,
	function()                                                   -- banjir lava
		local a = z + 3
		lantai(48, 8, KUNING)
		local y = top
		for i = 1, 4 do blok(0, y + 4, a + i * 10, 4, 4, BIRU, 4) end
		local lava = bahaya(polos(Vector3.new(12, 1, 48), Vector3.new(X, y - 4, a + 24), MERAH, Enum.Material.Neon))
		lava.CanCollide, lava.Transparency = false, 0.4
		gerak(lava, function(t) return Vector3.new(0, math.clamp(math.sin(t * 0.8) * 8, 0, 5.5), 0) end)
	end,
	function()                                                   -- rantai teleport
		local pulau = {}
		for i = 1, 4 do pulau[i] = lanjut(i == 1 and 3 or 14, Vector3.new(8, 2, 8), warna(i)) end
		for i = 1, 3 do
			local pad = polos(Vector3.new(3, 0.4, 3), pulau[i].Position + Vector3.new(0, 1.3, 2), PINK, Enum.Material.Neon)
			sentuh(pad, function(_, char) char:PivotTo(CFrame.new(pulau[i + 1].Position + Vector3.new(0, 4, -2))) end)
		end
	end,
	function()                                                   -- slalom es
		local a = z + 3
		local p = lantai(54, 12, rgb(160, 230, 255))
		p.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.05, 0, 100, 1)
		for i = 1, 5 do mematikan(blok(selang(i, 2.5), top + 4, a + i * 9, 7, 2, MERAH, 4)) end
	end,
}

---------------------------------------------------------------- CHECKPOINT & GLITTER
local function emitter(parent, color, rate, speed, life)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.5
	e.Size = NumberSequence.new(0.9, 0)
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(60, 60)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Acceleration = Vector3.new(0, -18, 0)
	e.Rate = rate
	e.Parent = parent
	return e
end

local function papan(parent, text)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(14, 3)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.MaxDistance = 150
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.TextColor3 = PUTIH
	t.TextStrokeTransparency = 0
	t.Font = Enum.Font.FredokaOne
	t.Text = text
	t.Parent = gui
	gui.Parent = parent
	return t
end

local hadiahFinish  -- diisi di bagian senjata

local function checkpoint(judul, world, stage)
	local index = #checkpoints + 1
	local lebar = (stage == 0 or stage == STAGE_PER_WORLD) and 16 or 12
	local pad = brick(Vector3.new(X, top - 1, z + lebar / 2), Vector3.new(lebar, 2, lebar), stage == 0 and PUTIH or W.pad)
	local tengah = Vector3.new(X, top, z + lebar / 2)
	z += lebar

	emitter(pad, KUNING, 4, 8, 1.5)
	local burst = {}
	for _, c in ipairs({ MERAH, BIRU, HIJAU, PINK }) do
		local e = emitter(pad, c, 90, 35, 2.5)
		e.Enabled = false
		table.insert(burst, e)
	end

	local tiang = brick(tengah + Vector3.new(-lebar / 2 + 1, 4, 0), Vector3.new(2, 8, 2), PUTIH)
	local t = papan(tiang, judul)
	checkpoints[index] = { pos = tengah, world = world, stage = stage }

	pad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		local now = player and progress[player]
		if not now or index <= now or checkpoints[now].world ~= world then return end
		local hum = hit.Parent:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end

		progress[player] = index
		player.leaderstats.Stage.Value = stage
		for _, e in ipairs(burst) do e.Enabled = true end
		t.Text = "🎉 HORE " .. player.DisplayName .. "! 🎉"
		if stage == STAGE_PER_WORLD then
			hadiahFinish(player, WORLDS[world].hadiah)
		end
		task.delay(1.5, function()
			for _, e in ipairs(burst) do e.Enabled = false end
		end)
		task.delay(4, function() t.Text = judul end)
	end)
	return tengah
end

---------------------------------------------------------------- PORTAL & LANGIT
local function portal(tengah, world, tujuanWorld)
	local p = tengah + Vector3.new(0, 0, 5)
	brick(p + Vector3.new(-5, 6, 0), Vector3.new(2, 12, 2), KUNING)
	brick(p + Vector3.new(5, 6, 0), Vector3.new(2, 12, 2), KUNING)
	local atas = brick(p + Vector3.new(0, 13, 0), Vector3.new(12, 2, 2), KUNING)
	papan(atas, "PORTAL ke " .. WORLDS[tujuanWorld].nama)

	local pintu = Instance.new("Part")
	pintu.Size, pintu.Position = Vector3.new(8, 12, 0.5), p + Vector3.new(0, 6, 0)
	pintu.Anchored, pintu.CanCollide = true, false
	pintu.Material, pintu.Color, pintu.Transparency = Enum.Material.ForceField, PINK, 0.2
	pintu.Parent = map
	emitter(pintu, PUTIH, 30, 6, 1)
	table.insert(portals, { pintu = pintu, world = world, tujuan = tujuanWorld })
end

local function langit(panjang)
	local kotak = Instance.new("Model")
	kotak.Name = "Langit"
	pcall(function() kotak.ModelStreamingMode = Enum.ModelStreamingMode.Persistent end)
	local function dinding(size, pos)
		local d = Instance.new("Part")
		d.Size, d.Position, d.Color = size, pos, W.langit
		d.Material = Enum.Material.SmoothPlastic
		d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
		d.Parent = kotak
	end
	local zAwal, zAkhir = -300, panjang + 300
	local potong = math.ceil((zAkhir - zAwal) / 2000)
	local p = (zAkhir - zAwal) / potong
	for i = 1, potong do
		local zt = zAwal + (i - 0.5) * p
		dinding(Vector3.new(1000, 4, p), Vector3.new(X, TINGGI - 150, zt))  -- bawah
		dinding(Vector3.new(1000, 4, p), Vector3.new(X, TINGGI + 450, zt))  -- atas
		dinding(Vector3.new(4, 600, p), Vector3.new(X - 500, TINGGI + 150, zt))
		dinding(Vector3.new(4, 600, p), Vector3.new(X + 500, TINGGI + 150, zt))
	end
	dinding(Vector3.new(1000, 600, 4), Vector3.new(X, TINGGI + 150, zAwal))
	dinding(Vector3.new(1000, 600, 4), Vector3.new(X, TINGGI + 150, zAkhir))
	kotak.Parent = map
end

---------------------------------------------------------------- BANGUN KEDUA WORLD
local awalWorld = {}
for w, world in ipairs(WORLDS) do
	W, X, z, top = world, world.x, 0, TINGGI
	awalWorld[w] = #checkpoints + 1
	checkpoint(world.nama .. " - START", w, 0)
	local finish
	for stage, tantangan in ipairs(w == 1 and T1 or T2) do
		tantangan()
		z += 4
		local judul = stage == STAGE_PER_WORLD and "🏆 FINISH 🏆" or ("Checkpoint " .. stage)
		finish = checkpoint(judul, w, stage)
		if stage % 5 == 0 then task.wait() end
	end
	portal(finish, w, w % #WORLDS + 1)
	langit(z)
end

---------------------------------------------------------------- SENJATA
local TweenService = game:GetService("TweenService")

-- Isi id dengan ID Game Pass (harga asli diatur di Creator Hub). Pisau gratis.
local GAMEPASS = {
	{ nama = "Pistol", id = 2132981321, harga = 10 },
	{ nama = "Peluncur Ledakan", id = 2133039241, harga = 15 },
	{ nama = "Bom", id = 2133356895, harga = 20 },
}

local AMAN = 11   -- radius aman di sekitar tiap checkpoint (anti ganggu)
local milik = {}  -- [player] = { [namaSenjata] = true }
local notif = {}

local function beritahu(player, teks)
	local t = notif[player]
	if not t then return end
	t.Text = teks
	task.delay(3, function() if t.Text == teks then t.Text = "" end end)
end

local function diZonaAman(pos)
	for _, cp in ipairs(checkpoints) do
		if (pos - cp.pos).Magnitude < AMAN then return true end
	end
	return false
end

local function akar(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root then return root, hum end
end

local function lukai(korban, damage)
	local root, hum = akar(korban)
	if diObby[korban] and root and not diZonaAman(root.Position) then hum:TakeDamage(damage) end
end

local function sekitar(pos, radius, penyerang, damage)
	for _, lain in ipairs(Players:GetPlayers()) do
		local root = akar(lain)
		if lain ~= penyerang and root and (root.Position - pos).Magnitude < radius then
			lukai(lain, damage)
		end
	end
end

local function ledakan(pos, penyerang, radius, damage)
	local e = Instance.new("Explosion")  -- hanya efek, tidak merusak map
	e.Position, e.BlastPressure, e.DestroyJointRadiusPercent, e.BlastRadius = pos, 0, 0, radius
	e.Parent = workspace
	sekitar(pos, radius, penyerang, damage)
end

local function proyektil(player, asal, kecepatan, gravitasi, ukuran, color, kena)
	local p = polos(Vector3.one * ukuran, asal, color, Enum.Material.Neon)
	p.Shape, p.CanCollide, p.CanTouch, p.CanQuery = Enum.PartType.Ball, false, false, false
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, p }
	task.spawn(function()
		local umur = 0
		while umur < 2.5 do
			local dt = RunService.Heartbeat:Wait()
			umur += dt
			kecepatan += Vector3.new(0, -gravitasi * dt, 0)
			local hasil = workspace:Raycast(p.Position, kecepatan * dt, params)
			if hasil then
				kena(hasil.Position, hasil.Instance)
				break
			end
			p.Position += kecepatan * dt
		end
		p:Destroy()
	end)
end

local function korbanDari(instance)
	local model = instance:FindFirstAncestorOfClass("Model")
	return model and Players:GetPlayerFromCharacter(model)
end

---------------------------------------------------------------- MODEL 3D
-- grip = posisi pegangan (pecahan dari ukuran model), putar = arah hadap (derajat)
local PEGANGAN = {
	Pisau = { grip = Vector3.new(0, -0.32, 0), putar = -90 },
	-- Sudut 90 membalik orientasi 180 derajat dari pengaturan lama (-90).
	Pistol = { grip = Vector3.new(-0.35, -0.15, 0), putar = 90 },
	["Peluncur Ledakan"] = { grip = Vector3.new(-0.22, -0.25, 0), putar = 90 },
}

-- Nama objek di ServerStorage/ModelSenjata harus sesuai pemetaan ini.
-- Hasil import OBJ sebaiknya berupa satu MeshPart untuk setiap aset.
local NAMA_MODEL = {
	Pisau = "Pedang",
	Pistol = "Pistol",
	Bom = "Bom",
	["Peluncur Ledakan"] = "Pelontar",
}

local function salinModel(nama, panjang)
	local folder = game:GetService("ServerStorage"):FindFirstChild("ModelSenjata")
	local namaModel = NAMA_MODEL[nama] or nama
	local asli = folder and folder:FindFirstChild(namaModel)
	if asli and not asli:IsA("MeshPart") then
		asli = asli:FindFirstChildWhichIsA("MeshPart", true)
	end
	if not asli or not asli:IsA("MeshPart") then
		warn("Model senjata tidak ditemukan atau bukan MeshPart: " .. namaModel)
		return nil
	end
	local m = asli:Clone()
	local ukuranTerbesar = math.max(m.Size.X, m.Size.Y, m.Size.Z)
	if ukuranTerbesar > 0 then
		m.Size *= panjang / ukuranTerbesar
	end
	m.Anchored, m.CanCollide, m.Massless = false, false, true
	return m
end

---------------------------------------------------------------- DATA SENJATA
local SENJATA = {
	Pistol = { ukuran = Vector3.new(0.5, 0.8, 2), warna = rgb(50, 50, 55), jeda = 0.4,
		aksi = function(player, root)
			proyektil(player, root.Position + root.CFrame.LookVector * 3, root.CFrame.LookVector * 220, 0, 0.4, KUNING,
				function(_, benda)
					local k = korbanDari(benda)
					if k then lukai(k, 20) end
				end)
		end },
	["Peluncur Ledakan"] = { ukuran = Vector3.new(1.2, 1.2, 4), warna = HIJAU, jeda = 3,
		aksi = function(player, root)
			proyektil(player, root.Position + root.CFrame.LookVector * 3, root.CFrame.LookVector * 80, 0, 1.4, ORANYE,
				function(pos) ledakan(pos, player, 10, 45) end)
		end },
	Pisau = { ukuran = Vector3.new(0.2, 2.2, 0.6), warna = PUTIH, jeda = 0.4,
		aksi = function(player, root)
			sekitar(root.Position + root.CFrame.LookVector * 3, 4, player, 18)
		end },
	Bom = { ukuran = Vector3.new(1.6, 1.6, 1.6), warna = rgb(30, 30, 30), jeda = 6,
		aksi = function(player, root)
			local b = salinModel("Bom", 2.5)
			if not b then
				b = polos(Vector3.one * 2.5, root.Position, rgb(30, 30, 30))
				b.Shape = Enum.PartType.Ball
			end
			b.Anchored, b.CanCollide = true, false
			b.Position = root.Position - Vector3.new(0, 1.5, 0)
			b.Parent = map
			local kedip = Instance.new("Highlight")
			kedip.FillColor, kedip.Enabled = MERAH, false
			kedip.Parent = b
			task.spawn(function()
				for i = 1, 8 do
					kedip.Enabled = i % 2 == 1
					task.wait(0.25)
				end
				ledakan(b.Position, player, 12, 60)
				b:Destroy()
			end)
		end },
}

---------------------------------------------------------------- ANIMASI SENJATA: IDLE, SWING, DAN RECOIL
-- Grip dianimasikan di server agar perubahan terlihat oleh pemain lain.
local GERAKAN_PEGANG = {
    Pistol = { bob = 0.035, ayun = 2, putar = 2, kecepatan = 3.4 },
    ["Peluncur Ledakan"] = { bob = 0.025, ayun = 1.5, putar = 1.5, kecepatan = 2.7 },
    Pisau = { bob = 0.035, ayun = 2.5, putar = 2.5, kecepatan = 3.8 },
    Bom = { bob = 0.03, ayun = 2, putar = 2, kecepatan = 3.0 },
}

local DURASI_GERAK_SERANG = { Pisau = 0.42, Pistol = 0.24, ["Peluncur Ledakan"] = 0.38, Bom = 0.30 }

local function pasangAnimasiPegang(tool, player, nama)
    local gerak = GERAKAN_PEGANG[nama]
    if not gerak then return end

    local koneksi
    local gripAwal
    local waktuMulai = 0

    local function berhenti()
        if koneksi then koneksi:Disconnect(); koneksi = nil end
        if gripAwal then pcall(function() tool.Grip = gripAwal end) end
    end

    tool.Equipped:Connect(function()
        berhenti()
        gripAwal = tool.Grip
        waktuMulai = os.clock()

        koneksi = RunService.Heartbeat:Connect(function()
            if not tool.Parent or not player.Character or tool.Parent ~= player.Character then
                berhenti()
                return
            end

            local t = (os.clock() - waktuMulai) * gerak.kecepatan
            local bob = math.sin(t) * gerak.bob
            local pitch = math.sin(t * 0.8) * gerak.ayun
            local roll = math.cos(t * 0.65) * gerak.putar
            local gerakSerang = CFrame.new()
            local mulaiSerang = tool:GetAttribute("WaktuSerang")

            if typeof(mulaiSerang) == "number" then
                local durasi = DURASI_GERAK_SERANG[nama] or 0.3
                local alpha = (os.clock() - mulaiSerang) / durasi
                if alpha >= 1 then
                    tool:SetAttribute("WaktuSerang", nil)
                elseif alpha >= 0 then
                    if nama == "Pisau" then
                        -- Tebasan ke DEPAN: dorong pedang ke arah depan karakter,
                        -- disertai putaran menukik. Hindari ayunan menyamping pada sumbu Z.
                        local tebas = math.sin(alpha * math.pi)
                        local dorongMaju = -0.95 * tebas
                        local menukik = -105 * tebas
                        gerakSerang = CFrame.new(0, 0.08 * tebas, dorongMaju)
                            * CFrame.Angles(math.rad(menukik), 0, math.rad(8 * tebas))
                        -- Grip bekerja terbalik, jadi dibalik supaya tebasan ke depan
                        gerakSerang = gerakSerang:Inverse()
                    elseif nama == "Pistol" then
                        -- Recoil pistol: senjata terdorong ke belakang dan sedikit terangkat.
                        local kick = math.sin(alpha * math.pi)
                        gerakSerang = CFrame.new(0, 0.05 * kick, 0.48 * kick)
                            * CFrame.Angles(math.rad(-24 * kick), 0, math.rad(3 * kick))
                    elseif nama == "Peluncur Ledakan" then
                        -- Recoil pelontar lebih kuat dan berlangsung sedikit lebih lama.
                        local kick = math.sin(alpha * math.pi)
                        gerakSerang = CFrame.new(0, 0.12 * kick, 0.85 * kick)
                            * CFrame.Angles(math.rad(-32 * kick), 0, math.rad(5 * kick))
                    elseif nama == "Bom" then
                        local lempar = math.sin(alpha * math.pi)
                        gerakSerang = CFrame.new(0, 0.25 * lempar, 0.18 * lempar)
                            * CFrame.Angles(math.rad(-18 * lempar), 0, math.rad(-12 * lempar))
                    end
                end
            end

            local idle = gripAwal * CFrame.new(0, bob, 0)
                * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
            tool.Grip = idle * gerakSerang
        end)
    end)

    tool.Unequipped:Connect(berhenti)
    tool.Destroying:Connect(berhenti)
end

---------------------------------------------------------------- PASANG SENJATA
local function pasang(player, nama)
	local data = SENJATA[nama]
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not diObby[player] or not data or not backpack or backpack:FindFirstChild(nama) or (player.Character and player.Character:FindFirstChild(nama)) then return end
	local tool = Instance.new("Tool")
	tool.Name, tool.CanBeDropped = nama, false
	tool.RequiresHandle = true

	local h = salinModel(nama, math.max(data.ukuran.X, data.ukuran.Y, data.ukuran.Z))
	if h then
		local atur = PEGANGAN[nama]
		if atur then
			tool.Grip = CFrame.new(h.Size * atur.grip) * CFrame.Angles(0, math.rad(atur.putar), 0)
		end
	else  -- model belum ada: pakai balok sederhana sebagai pengganti
		h = Instance.new("Part")
		h.Size, h.Color, h.CanCollide = data.ukuran, data.warna, false
		h.Massless = true
	end
	h.Name = "Handle"
	h.Parent = tool

	pasangAnimasiPegang(tool, player, nama)

	local siapPakai = true
	tool.Activated:Connect(function()
		local root = akar(player)
		if not diObby[player] or not siapPakai or not root then return end
		if diZonaAman(root.Position) then
			beritahu(player, "Senjata tidak bisa dipakai di area checkpoint")
			return
		end
		siapPakai = false
		tool:SetAttribute("WaktuSerang", os.clock())
		data.aksi(player, root)
		task.wait(data.jeda)
		if tool and tool.Parent then siapPakai = true end
	end)
	tool.Parent = backpack
end

local function beri(player, nama)
	milik[player] = milik[player] or {}
	milik[player][nama] = true
	pasang(player, nama)
end

---------------------------------------------------------------- GAMEPASS
local function cekGamepass(player)
	beri(player, "Pisau")  -- gratis untuk semua pemain
	for _, g in ipairs(GAMEPASS) do
		if g.id ~= 0 then
			local ok, punya = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, g.id)
			if ok and punya then beri(player, g.nama) end
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, dibeli)
	if not dibeli then return end
	for _, g in ipairs(GAMEPASS) do
		if g.id == id then
			-- event berasal dari client: cek kepemilikan di server sebelum memberi
			local ok, punya = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
			if ok and punya then beri(player, g.nama) end
		end
	end
end)

-- ETALASE DI CHECKPOINT AWAL: tampilkan keempat aset 3D, bukan balok kuning.
-- Semua model harus tersedia di ServerStorage/ModelSenjata.
local ETALASE = {
    { nama = "Pisau", label = "Pedang", ukuran = 5, gratis = true },
    { nama = "Pistol", label = "Pistol", ukuran = 4 },
    { nama = "Bom", label = "Bom", ukuran = 3 },
    { nama = "Peluncur Ledakan", label = "Pelontar", ukuran = 5 },
}

for _, world in ipairs(WORLDS) do
    for i, item in ipairs(ETALASE) do
        local kolom = (i - 1) % 2
        local baris = math.floor((i - 1) / 2)
        local pos = Vector3.new(world.x + (kolom == 0 and -7 or 7), TINGGI + 2.5, 4 + baris * 10)

        local display = salinModel(item.nama, item.ukuran)
        if display then
            display.Name = "Display_" .. item.label
            display.Anchored = true
            display.CanCollide = false
            display.Massless = true
            display.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(25), math.rad(-8))
            display.Parent = map
        else
            -- Penanda sederhana hanya muncul jika aset 3D belum dimasukkan.
            display = brick(pos, Vector3.new(1.5, 1.5, 1.5), KUNING)
            warn("Etalase memakai penanda sementara; aset belum ditemukan: " .. item.label)
        end

        local title = papan(display, item.label)
        title.Parent.StudsOffset = Vector3.new(0, 2.2, 0)
        title.Parent.Size = UDim2.fromScale(4, 1)

        local pp = Instance.new("ProximityPrompt")
        pp.ActionText = item.gratis and "Ambil" or "Beli / Tes"
        pp.ObjectText = item.label
        pp.MaxActivationDistance = 7
        pp.RequiresLineOfSight = false
        pp.Parent = display
        pp.Triggered:Connect(function(player)
            if item.gratis then
                beri(player, item.nama)
                beritahu(player, "Pedang diberikan!")
            elseif milik[player] and milik[player][item.nama] then
                beritahu(player, "Kamu sudah punya " .. item.label)
            else
                local id = 0
                for _, g in ipairs(GAMEPASS) do
                    if g.nama == item.nama then id = g.id end
                end
                if id ~= 0 then
                    MarketplaceService:PromptGamePassPurchase(player, id)
                elseif RunService:IsStudio() then
                    beri(player, item.nama)
                    beritahu(player, "Mode tes: " .. item.label .. " diberikan gratis di Studio")
                else
                    beritahu(player, item.label .. " belum dijual. Atur Game Pass ID terlebih dahulu.")
                end
            end
        end)
    end
end

---------------------------------------------------------------- TELEPORT PORTAL
local function pindah(player, index)
	local char = player.Character
	if not char then return end
	siap[player] = nil  -- matikan cek jatuh selama dipindah
	local pos = checkpoints[index].pos + Vector3.new(0, 4, 0)
	pcall(function() player:RequestStreamAroundAsync(pos) end)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not diObby[player] then return end
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(CFrame.lookAlong(pos, Vector3.zAxis))
	siap[player] = char
end

for _, info in ipairs(portals) do
	info.pintu.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		local now = player and progress[player]
		if not now then return end
		local cp = checkpoints[now]
		-- hanya bisa dipakai setelah mencapai FINISH world ini
		if cp.world ~= info.world or cp.stage ~= STAGE_PER_WORLD then return end
		local index = awalWorld[info.tujuan]
		progress[player] = index
		player.leaderstats.World.Value = info.tujuan
		player.leaderstats.Stage.Value = 0
		pindah(player, index)
	end)
end

---------------------------------------------------------------- GERAK, ZONA, BAHAYA, JATUH
RunService.Heartbeat:Connect(function()
	local t = workspace:GetServerTimeNow()
	for _, f in ipairs(animasi) do f(t) end

	for player, index in pairs(progress) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not (root and hum and hum.Health > 0 and siap[player] == char) then continue end
		local pos = root.Position

		-- batas jatuh mengikuti checkpoint terendah (sekarang atau berikutnya)
		local dasar = checkpoints[index].pos.Y
		local depan = checkpoints[index + 1]
		if depan and depan.world == checkpoints[index].world then dasar = math.min(dasar, depan.pos.Y) end
		if pos.Y < dasar - 30 then
			hum.Health = 0
			continue
		end

		for _, p in ipairs(hazards) do
			if not p:GetAttribute("Mati") and (p.Position - pos).Magnitude < 30 then
				local d = p.CFrame:PointToObjectSpace(pos)
				local h = p.Size / 2
				if math.abs(d.X) < h.X + 0.8 and math.abs(d.Y) < h.Y + 3.1 and math.abs(d.Z) < h.Z + 0.8 then
					hum.Health = 0
				end
			end
		end

		local lompat, lari = LOMPAT_NORMAL, LARI_NORMAL
		for _, zn in ipairs(zones) do
			local d = pos - zn.part.Position
			local h = zn.part.Size / 2
			if math.abs(d.X) < h.X + 1 and math.abs(d.Z) < h.Z + zn.lebih and d.Y > 0 and d.Y < 8 then
				lompat, lari = zn.lompat or lompat, zn.lari or lari
			end
		end
		if hum.JumpHeight ~= lompat then hum.JumpHeight = lompat end
		if hum.WalkSpeed ~= lari then hum.WalkSpeed = lari end
	end
end)

---------------------------------------------------------------- MESIN TANTANGAN CROWN
-- K = alat bangun satu tantangan. Koordinat LOKAL: x = kiri/kanan, y = tinggi dari lantai awal,
-- z = jarak maju. Setiap tantangan mengembalikan (panjang, selisihTinggi) untuk checkpoint berikutnya.
-- Semua gerakan lewat K:anim (satu Heartbeat per arena), jadi tidak ada loop atau timer yang tertinggal.
local CrownMesin = {}
do
	local K = {}
	K.__index = K
	CrownMesin.K = K
	local G = 196.2
	CrownMesin.G = G

	function CrownMesin.baru(m, warna, x, y, z)
		return setmetatable({ m = m, warna = warna, X = x, Y = y, Z = z }, K)
	end

	function K:w(i) return self.warna[(i - 1) % #self.warna + 1] end
	function K:pos(x, y, z) return Vector3.new(self.X + x, self.Y + y, self.Z + z) end
	function K:lokal(pos) return pos.X - self.X, pos.Y - self.Y, pos.Z - self.Z end

	-- balok anchored; (x, y, z) = titik TENGAH
	function K:benda(x, y, z, sx, sy, sz, color, mat)
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size, p.Position = Vector3.new(sx, sy, sz), self:pos(x, y, z)
		p.Color, p.Material = color, mat or Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = self.m.folder
		return p
	end
	-- pijakan; y = permukaan atas
	function K:blok(x, y, z, sx, sz, color, mat, tebal)
		tebal = tebal or 1.5
		return self:benda(x, y - tebal / 2, z, sx, tebal, sz, color, mat)
	end
	function K:hias(x, y, z, sx, sy, sz, color, mat)
		local p = self:benda(x, y, z, sx, sy, sz, color, mat)
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		return p
	end
	function K:bola(x, y, z, d, color, mat)
		local p = self:hias(x, y, z, d, d, d, color, mat)
		p.Shape = Enum.PartType.Ball
		return p
	end
	-- cakram pijakan bundar; y = permukaan atas
	function K:cakram(x, y, z, d, color, mat, tebal)
		tebal = tebal or 1.5
		local p = self:benda(x, y - tebal / 2, z, tebal, d, d, color, mat)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame = CFrame.new(self:pos(x, y - tebal / 2, z)) * CFrame.Angles(0, 0, math.pi / 2)
		return p
	end
	function K:lantai(panjang, lebar, color, mat)
		return self:blok(0, 0, (panjang + 2) / 2, lebar, panjang - 2, color or self:w(1), mat)
	end
	function K:es(p)
		p.Material = Enum.Material.Ice
		p.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.02, 0, 100, 1)
		return p
	end

	function K:bahaya(p)
		p.CanCollide, p.CanTouch = false, false
		table.insert(self.m.bahaya, p)
		return p
	end
	function K:aktif(p, nyala) -- nyalakan / matikan bahaya
		p:SetAttribute("Mati", not nyala)
		p.Transparency = nyala and 0.1 or 1
	end
	function K:ada(p, padat, samar)
		if p.CanCollide ~= padat then
			p.CanCollide = padat
			p.Transparency = padat and 0 or (samar or 0.85)
		end
	end

	function K:anim(f) table.insert(self.m.animasi, f) end

	-- apakah pemain berdiri di atas balok p (balok boleh berputar pada sumbu Y)
	function K:di(p, pos)
		local d = p.CFrame:PointToObjectSpace(pos)
		local h = p.Size / 2
		return math.abs(d.X) < h.X + 0.8 and math.abs(d.Z) < h.Z + 0.8 and d.Y > h.Y and d.Y < h.Y + 4.5
	end
	-- versi berbasis koordinat lokal, untuk cakram dan zona kotak
	function K:dalam(o, x, y, z, rx, rz, tinggi)
		local px, py, pz = self:lokal(o.pos)
		return math.abs(px - x) < rx and math.abs(pz - z) < rz and py > y and py < y + (tinggi or 5)
	end
	function K:siapa(p, orang)
		for _, o in orang do
			if self:di(p, o.pos) then return o end
		end
	end

	function K:gagal(o) o.gagal = true end
	function K:pindah(o, x, y, z)
		local tujuan = self:pos(x, y + 3.5, z)
		o.root.AssemblyLinearVelocity = Vector3.zero
		o.char:PivotTo(CFrame.lookAlong(tujuan, Vector3.zAxis))
		o.pos = tujuan
	end
	function K:gaya(o, percepatan) o.gaya += percepatan end -- diterapkan lewat VectorForce
	function K:tulis(o, teks) o.status = teks end

	-- pijakan bergerak yang bisa dinaiki (fisika milik server). setel(geser, putar)
	function K:kendaraan(x, y, z, sx, sz, color, mat, tebal)
		tebal = tebal or 1.5
		local p = self:blok(x, y, z, sx, sz, color, mat, tebal)
		local asal = p.Position
		local att = Instance.new("Attachment")
		att.Parent = p
		local ap = Instance.new("AlignPosition")
		ap.Mode = Enum.PositionAlignmentMode.OneAttachment
		ap.Attachment0, ap.MaxForce, ap.MaxVelocity, ap.Responsiveness = att, 1e9, 100, 50
		ap.Position, ap.Parent = asal, p
		local ao = Instance.new("AlignOrientation")
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0, ao.MaxTorque, ao.Responsiveness = att, 1e9, 100
		ao.CFrame, ao.Parent = CFrame.identity, p
		p.Anchored = false
		p:SetNetworkOwner(nil)
		local function setel(geser, putar)
			ap.Position = asal + geser
			if putar then ao.CFrame = putar end
		end
		return p, setel, asal
	end

	function K:papan(p, teks, ukuran)
		local g = Instance.new("BillboardGui")
		g.Size, g.StudsOffset, g.MaxDistance = UDim2.fromScale(ukuran or 10, 3), Vector3.new(0, 4, 0), 140
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(1, 1), 1, true
		t.Font, t.TextColor3, t.TextStrokeTransparency = Enum.Font.FredokaOne, Color3.new(1, 1, 1), 0
		t.Text, t.Parent, g.Parent = teks, g, p
		return t
	end

	-- Urutan boleh diacak, tetapi hanya di dalam tingkatnya: mudah (1-3), sedang (4-7), sulit (8-10).
	function CrownMesin.susun(daftar, rng)
		local hasil = {}
		for _, tingkat in { { 1, 3 }, { 4, 7 }, { 8, 10 } } do
			local isi = {}
			for i = tingkat[1], tingkat[2] do table.insert(isi, daftar[i]) end
			while #isi > 0 do table.insert(hasil, table.remove(isi, rng:NextInteger(1, #isi))) end
		end
		return hasil
	end
end

local TANTANGAN = {} -- [nama map] = { {nama, fungsi}, ... } tepat 10, urut dari mudah ke sulit
do
local G = CrownMesin.G
local V = Vector3.new
local M = Enum.Material
local PI = math.pi
local MERAH, PUTIH, KUNING = Color3.fromRGB(196, 40, 28), Color3.fromRGB(242, 243, 243), Color3.fromRGB(245, 205, 48)
local HITAM, COKLAT, HIJAU = Color3.fromRGB(35, 30, 38), Color3.fromRGB(105, 64, 40), Color3.fromRGB(60, 150, 60)
local ABU, ORANYE, ES = Color3.fromRGB(110, 112, 122), Color3.fromRGB(255, 120, 20), Color3.fromRGB(170, 230, 255)

---------------------------------------------------------------- 1. PERMEN PELANGI
TANTANGAN["Permen Pelangi"] = {
	{ "Lompat Lolipop", function(K)
		for i, y in { 0, 1, 2, 1, 0 } do
			local x, z = (i % 2 * 2 - 1) * 3, i * 8 - 3
			K:cakram(x, y, z, 6, K:w(i))
			K:hias(x, y - 7, z, 0.8, 11, 0.8, PUTIH)
		end
		return 40, 0
	end },
	{ "Cokelat Tenggelam", function(K)
		for i = 1, 5 do
			local p = K:blok((i % 2 * 2 - 1) * 2, 0, i * 9 - 3, 6, 6, COKLAT)
			local asal, turun = p.Position, 0
			K:anim(function(_, orang, dt)
				turun = math.clamp(turun + (K:siapa(p, orang) and 4 or -6) * dt, 0, 9)
				p.Position = asal - V(0, turun, 0)
			end)
		end
		return 45, 0
	end },
	{ "Jelly Kenyal", function(K)
		for i = 0, 1 do
			local jeli = K:blok(0, i * 9, 6 + i * 9, 8, 5, K:w(i + 4), M.Glass, 2)
			jeli.Transparency = 0.25
			table.insert(K.m.zona, { part = jeli, lompat = 16, lebih = 1 })
		end
		K:blok(0, 18, 27, 10, 8, K:w(2))
		return 31, 18
	end },
	{ "Wafer Rapuh", function(K)
		for i = 1, 8 do
			local p = K:blok(math.sin(i) * 3, 0, i * 6 - 1, 4, 4, Color3.fromRGB(222, 170, 90), M.Wood, 0.8)
			local injak
			K:anim(function(t, orang)
				if not injak and p.CanCollide and K:siapa(p, orang) then injak = t end
				if injak then
					local u = t - injak
					p.Color = ORANYE
					if u > 3.6 then injak = nil; K:ada(p, true); p.Color = Color3.fromRGB(222, 170, 90)
					elseif u > 0.6 then K:ada(p, false) end
				end
			end)
		end
		return 49, 0
	end },
	{ "Tongkat Permen Berputar", function(K)
		K:cakram(0, 0, 18, 30, K:w(6))
		local bar = K:bahaya(K:benda(0, 1, 18, 28, 1, 1.4, MERAH))
		local strip = {}
		for i = 1, 6 do strip[i] = K:hias(0, 1, 18, 1.6, 1.1, 1.5, PUTIH) end
		K:anim(function(t)
			bar.CFrame = CFrame.new(K:pos(0, 1, 18)) * CFrame.Angles(0, t * 1.5 + math.sin(t * 0.7) * 1.6, 0)
			for i, s in strip do s.CFrame = bar.CFrame * CFrame.new(i * 4 - 14, 0, 0) end
		end)
		return 33, 0
	end },
	{ "Hujan Gumball", function(K)
		K:lantai(48, 12, K:w(5))
		for i = 1, 6 do
			local b = K:bahaya(K:bola(0, 8, i * 7, 3.5, K:w(i)))
			K:anim(function(t)
				b.Position = K:pos(math.sin(t * 1.2 + i * 1.7) * 5, 2 + math.abs(math.sin(t * 2.2 + i)) * 9, i * 7)
			end)
		end
		return 48, 0
	end },
	{ "Cokelat Press", function(K)
		K:lantai(44, 10, K:w(3))
		for i = 1, 3 do
			local kiri = K:bahaya(K:benda(-5, 4, i * 11, 5, 8, 3, COKLAT))
			local kanan = K:bahaya(K:benda(5, 4, i * 11, 5, 8, 3, COKLAT))
			K:anim(function(t)
				local buka = math.clamp(0.5 + math.sin(t * 1.6 + i * 2.1) * 1.2, 0, 1)
				kiri.Position = K:pos(-2.5 - buka * 6, 4, i * 11)
				kanan.Position = K:pos(2.5 + buka * 6, 4, i * 11)
			end)
		end
		return 44, 0
	end },
	{ "Kejaran Sirup", function(K)
		K:lantai(60, 10, K:w(4))
		for z = 14, 50, 12 do K:blok(0, 1.6, z, 10, 1.5, PUTIH, M.Sand, 1.6) end
		local ombak = K:bahaya(K:benda(0, 4, 2, 10, 8, 1, Color3.fromRGB(255, 80, 150), M.Glass))
		K:anim(function(t)
			local f = t % 9.5
			local jalan = f < 5.3
			K:aktif(ombak, jalan)
			ombak.Position = K:pos(0, 4, jalan and 2 + f * 11 or 2)
		end)
		return 60, 0
	end },
	{ "Panggil Warna", function(K)
		local WARNA = { { "MERAH", MERAH }, { "KUNING", KUNING }, { "HIJAU", HIJAU } }
		local ubin = {}
		for baris = 1, 10 do
			local geser = (baris * 2) % 3
			for kol = 1, 3 do
				local c = (kol + geser) % 3 + 1
				table.insert(ubin, { p = K:blok((kol - 2) * 5, 0, baris * 5 + 0.5, 4.8, 5, WARNA[c][2]), c = c })
			end
		end
		local teks = K:papan(K:hias(0, 8, 27, 1, 1, 1, PUTIH), "", 14)
		K:anim(function(t)
			local siklus, f = math.floor(t / 4), t % 4
			local aman = (siklus * 7 % 11) % 3 + 1
			teks.Text = "BERDIRI DI " .. WARNA[aman][1] .. (f < 2.2 and " (" .. math.ceil(2.2 - f) .. ")" or "!")
			teks.TextColor3 = WARNA[aman][2]
			for _, u in ubin do K:ada(u.p, f < 2.2 or u.c == aman) end
		end)
		return 53, 0
	end },
	{ "Menara Kue Berputar", function(K)
		for i, d in { 9, 7, 5, 3 } do K:hias(0, i * 3 - 2, 14, d, 3, d, K:w(i), M.Fabric) end
		for i = 1, 4 do
			local a0 = -PI / 2 + (i - 1) * PI / 2
			local _, setel, asal = K:kendaraan(math.cos(a0) * 7, i * 3, 14 + math.sin(a0) * 7, 5, 5, K:w(i + 2))
			K:anim(function(t)
				local a = a0 + t * 0.45
				setel(K:pos(math.cos(a) * 7, i * 3 - 0.75, 14 + math.sin(a) * 7) - asal)
			end)
		end
		K:blok(0, 12, 30, 8, 7, K:w(1))
		return 33.5, 12
	end },
}

---------------------------------------------------------------- 2. LAUTAN BIRU
TANTANGAN["Lautan Biru"] = {
	{ "Rakit Hanyut", function(K)
		for i = 1, 3 do
			local _, setel = K:kendaraan(0, 0, i * 11 - 4, 8, 8, COKLAT, M.WoodPlanks)
			K:anim(function(t) setel(V(math.sin(t * 0.9 + i * 1.6) * 6, 0, 0)) end)
		end
		return 33, 0
	end },
	{ "Pelampung Terbalik", function(K)
		for i = 1, 5 do
			local p = K:blok(0, 0, i * 9 - 3, 6, 6, K:w(i), nil, 1)
			local bawah = K:hias(0, -1.3, i * 9 - 3, 4, 1.5, 4, MERAH)
			local pusat = p.Position
			K:anim(function(t)
				local f = (t + i * 0.9) % 4.5
				local sudut = f > 3.5 and (f - 3.5) * PI * 2 or 0
				p.CFrame = CFrame.new(pusat) * CFrame.Angles(0, 0, sudut)
				bawah.CFrame = p.CFrame * CFrame.new(0, -1.3, 0)
				p.CanCollide = math.cos(sudut) > 0.9
			end)
		end
		return 45, 0
	end },
	{ "Gelembung Naik", function(K)
		K:blok(0, 0, 6, 8, 6, K:w(1))
		local kolom = K:hias(0, 11, 12, 6, 22, 6, ES, M.ForceField)
		K:blok(0, 18, 21, 10, 10, K:w(2))
		local gel = {}
		for i = 1, 6 do gel[i] = K:bola(0, 0, 12, 1 + i % 3 * 0.4, PUTIH, M.Glass) end
		K:anim(function(t, orang)
			for i, b in gel do b.Position = K:pos(math.sin(t * 2 + i) * 2, (t * 7 + i * 3.6) % 22, 12 + math.cos(t * 2 + i) * 2) end
			for _, o in orang do
				if K:dalam(o, 0, 0, 12, 3.5, 3.5, 22) then
					local vy = o.root.AssemblyLinearVelocity.Y
					K:gaya(o, V(0, G * (vy < 20 and 1.5 or 0.9), 0))
				end
			end
		end)
		kolom.Transparency = 0.5
		return 26, 18
	end },
	{ "Belut Listrik", function(K)
		K:lantai(51, 12, K:w(1))
		for i = 1, 6 do
			local z = i * 8 - 1
			local setrum = K:bahaya(K:benda(0, 0.3, z, 12, 0.5, 6, KUNING, M.Neon))
			local belut = K:hias(0, 0.8, z, 6, 0.6, 0.6, HITAM)
			K:anim(function(t)
				local f = (t + (i % 2) * 2) % 4
				K:aktif(setrum, f > 2.4)
				if f > 1.7 and f <= 2.4 then setrum.Transparency = 0.7 end
				belut.Position = K:pos(math.sin(t * 3 + i) * 3, 0.8, z)
			end)
		end
		return 51, 0
	end },
	{ "Ombak Pasang", function(K)
		for i = 1, 8 do
			local y = i % 3 == 0 and 4 or 0
			K:blok((i % 2 * 2 - 1) * 1.5, y, i * 7 - 2, 4.5, 4.5, ABU, M.Slate, 3 + y)
		end
		local air = K:bahaya(K:benda(0, -5, 29, 18, 1, 54, K:w(1), M.Glass))
		K:anim(function(t)
			local naik = math.clamp(math.sin(t * 0.8) * 9, -4, 2.2)
			air.Position, air.Transparency = K:pos(0, naik - 0.5, 29), 0.35
		end)
		return 56.5, 0
	end },
	{ "Kerang Raksasa", function(K)
		for i = 1, 4 do
			local z = i * 11 - 4
			K:blok(0, 0, z, 8, 8, Color3.fromRGB(255, 190, 200))
			K:bola(2.5, 1, z, 1.6, PUTIH, M.Neon)
			local tutup = K:hias(0, 7, z, 8, 1, 8, Color3.fromRGB(230, 140, 170))
			local gigit = K:bahaya(K:benda(0, 2.5, z, 6, 3, 6, MERAH))
			K:anim(function(t)
				local f = (t + i * 1.1) % 4
				local buka = f < 2.4 and 1 or f < 3 and 1 - (f - 2.4) / 0.6 or f < 3.5 and 0 or (f - 3.5) / 0.5
				tutup.CFrame = CFrame.new(K:pos(-4, 1, z)) * CFrame.Angles(0, 0, buka * 1.45) * CFrame.new(4, 0, 0)
				gigit:SetAttribute("Mati", buka > 0.2)
				gigit.Transparency = 1
			end)
		end
		return 44, 0
	end },
	{ "Lompatan Hiu", function(K)
		K:lantai(48, 3, COKLAT, M.WoodPlanks)
		for i = 1, 3 do
			local badan = K:bahaya(K:benda(-20, -8, i * 12, 5, 2.5, 2.5, ABU))
			local sirip = K:hias(-20, -6, i * 12, 1, 2, 0.5, ABU)
			K:anim(function(t)
				local x = (t * 15 + i * 17) % 52 - 26
				local y = -8 + math.max(0, math.cos(x / 14 * PI / 2)) * 11
				if math.abs(x) > 14 then y = -8 end
				badan.CFrame = CFrame.new(K:pos(x, y, i * 12)) * CFrame.Angles(0, 0, -x / 22)
				sirip.CFrame = badan.CFrame * CFrame.new(0, 2, 0)
			end)
		end
		return 48, 0
	end },
	{ "Jangkar Berayun", function(K)
		K:lantai(44, 6, K:w(1), M.WoodPlanks)
		for i = 1, 3 do
			local z = i * 11
			local jangkar = K:bahaya(K:benda(0, 2, z, 5, 3, 1.5, HITAM, M.Metal))
			local rantai = K:hias(0, 9, z, 0.5, 14, 0.5, ABU, M.Metal)
			K:anim(function(t)
				local engsel = CFrame.new(K:pos(0, 16, z)) * CFrame.Angles(0, 0, math.sin(t * 1.7 + i * 2) * 1.1)
				jangkar.CFrame = engsel * CFrame.new(0, -14, 0)
				rantai.CFrame = engsel * CFrame.new(0, -7, 0)
			end)
		end
		return 44, 0
	end },
	{ "Tentakel Gurita", function(K)
		K:lantai(52, 12, K:w(2))
		K:bola(-13, 2, 27, 10, Color3.fromRGB(150, 60, 160))
		for i = 1, 5 do
			local z = i * 9 + 1
			local lengan = K:hias(-8, 8, z, 15, 2, 2.5, Color3.fromRGB(150, 60, 160))
			K:anim(function(t)
				local f = (t + i * 0.55) % 3.6
				local sudut = f < 2.3 and 1.35 or f < 2.6 and 1.35 * (1 - (f - 2.3) / 0.3) or f < 3.1 and 0 or 1.35 * (f - 3.1) / 0.5
				lengan.CFrame = CFrame.new(K:pos(-8, 1, z)) * CFrame.Angles(0, 0, sudut) * CFrame.new(7.5, 0, 0)
			end)
			K:bahaya(lengan)
		end
		return 52, 0
	end },
	{ "Kapal Oleng", function(K)
		local dek = K:blok(0, 0, 25, 12, 44, COKLAT, M.WoodPlanks)
		local pusat = dek.Position
		local tong = {}
		for i = 1, 3 do
			tong[i] = K:bahaya(K:benda(0, 1.5, i * 11 + 2, 3, 3, 3, Color3.fromRGB(150, 90, 50), M.Wood))
			tong[i].Shape = Enum.PartType.Cylinder
		end
		K:anim(function(t)
			local miring = math.sin(t * 1.1) * 0.22
			dek.CFrame = CFrame.new(pusat) * CFrame.Angles(0, 0, miring)
			for i, p in tong do
				local x = math.sin(t * 1.1 - 1.3 + i * 1.9) * -5
				p.CFrame = dek.CFrame * CFrame.new(x, 2.25, (i - 2) * 11) * CFrame.Angles(0, PI / 2, 0)
			end
		end)
		return 47, 0
	end },
}

---------------------------------------------------------------- 3. GUNUNG API
TANTANGAN["Gunung Api"] = {
	{ "Lahar Mengalir", function(K)
		K:lantai(48, 12, HITAM, M.Basalt)
		for i = 1, 3 do
			local p = K:bahaya(K:benda(0, 0.4, 20, 12, 0.6, 3, ORANYE, M.Neon))
			K:anim(function(t) p.Position = K:pos(0, 0.4, 47 - (t * 9 + i * 15) % 45) end)
		end
		return 48, 0
	end },
	{ "Geyser Magma", function(K)
		K:lantai(46, 10, ABU, M.DiamondPlate)
		for i = 1, 5 do
			for sisi = 1, 2 do
				local x, z = (sisi * 2 - 3) * 2.5, i * 8
				local lubang = K:hias(x, 0.1, z, 4, 0.2, 4, HITAM)
				local sembur = K:bahaya(K:benda(x, 4, z, 4, 8, 4, ORANYE, M.Neon))
				K:anim(function(t)
					local f = (t + i * 1.1 + sisi * 1.5) % 3.2
					K:aktif(sembur, f > 2.2)
					lubang.Color = f > 1.4 and MERAH or HITAM
				end)
			end
		end
		return 46, 0
	end },
	{ "Cincin Api", function(K)
		K:lantai(46, 10, HITAM, M.Basalt)
		for i = 1, 3 do
			local sisi = {}
			-- bingkai: {geser x, geser y, lebar, tinggi}
			for n, b in { { 0, 6, 8, 1 }, { 0, -6, 8, 1 }, { -8, 0, 8, 13 }, { 8, 0, 8, 13 } } do
				sisi[n] = { p = K:bahaya(K:benda(0, 0, i * 12, b[3], b[4], 1, ORANYE, M.Neon)), x = b[1], y = b[2] }
			end
			K:anim(function(t)
				local cx, cy = math.cos(t * 1.3 + i * 2) * 2.5, 5 + math.sin(t * 1.3 + i * 2) * 2
				for _, s in sisi do s.p.Position = K:pos(cx + s.x, cy + s.y, i * 12) end
			end)
		end
		return 46, 0
	end },
	{ "Lempeng Tektonik", function(K)
		for i = 1, 5 do
			local _, setel = K:kendaraan(0, 0, i * 10 - 4, 10, 6, COKLAT, M.Slate)
			local arah = i % 2 * 2 - 1
			K:anim(function(t) setel(V(0, 0, math.sin(t * 1.3) * 2 * arah)) end)
		end
		K:bahaya(K:benda(0, -12, 27, 20, 1, 52, ORANYE, M.Neon))
		return 49, 0
	end },
	{ "Orbit Bola Api", function(K)
		for i = 1, 4 do
			local z = i * 11 - 4
			K:cakram(0, 0, z, 7, ABU, M.Basalt)
			for n = 1, 2 do
				local b = K:bahaya(K:bola(0, 2.5, z, 2, ORANYE, M.Neon))
				K:anim(function(t)
					local a = t * (1.6 + i * 0.15) * (i % 2 * 2 - 1) + n * PI + i
					b.Position = K:pos(math.cos(a) * 4, 2.5, z + math.sin(a) * 4)
				end)
			end
		end
		return 43.5, 0
	end },
	{ "Jembatan Runtuh", function(K)
		local ruas = {}
		for i = 1, 14 do ruas[i] = K:blok(0, 0, i * 3.6 + 0.5, 5, 3.6, COKLAT, M.WoodPlanks, 0.8) end
		local mulai
		K:anim(function(t, orang)
			if not mulai and ruas[1].CanCollide and K:siapa(ruas[1], orang) then mulai = t end
			if not mulai then return end
			local u = t - mulai
			for i, p in ruas do
				p.Color = u > i * 0.38 - 0.4 and ORANYE or COKLAT
				K:ada(p, u < i * 0.38 + 0.25, 1)
			end
			if u > 9 then
				mulai = nil
				for _, p in ruas do K:ada(p, true); p.Color = COKLAT end
			end
		end)
		K:bahaya(K:benda(0, -10, 27, 18, 1, 50, ORANYE, M.Neon))
		return 52.7, 0
	end },
	{ "Longsoran Batu", function(K)
		local a, b = K:pos(0, 0, 2), K:pos(0, 12, 42)
		local lereng = K:benda(0, 6, 22, 14, 1.5, (b - a).Magnitude, HITAM, M.Basalt)
		lereng.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.75, 0)
		K:blok(0, 12, 45, 14, 6, HITAM, M.Basalt)
		for i = 1, 3 do
			local batu = K:bahaya(K:bola(0, 0, 40, 4, COKLAT, M.Slate))
			K:anim(function(t)
				local u = (t * (0.3 + i * 0.04) + i * 0.37) % 1
				batu.CFrame = CFrame.new(K:pos((i - 2) * 4.5, 14 - 10.8 * u, 42 - 36 * u)) * CFrame.Angles(-t * 6, 0, 0)
			end)
		end
		return 48, 12
	end },
	{ "Bom Vulkanik", function(K)
		K:lantai(46, 16, ABU, M.Slate)
		local rng = Random.new()
		for i = 1, 6 do
			local tanda = K:hias(0, 0.15, 10, 6, 0.2, 6, MERAH, M.Neon)
			local bom = K:bahaya(K:bola(0, 30, 10, 5, ORANYE, M.Neon))
			local siklus, x, z = -1, 0, 10
			K:anim(function(t)
				local u = t / 2.4 + i / 6
				if math.floor(u) ~= siklus then
					siklus, x, z = math.floor(u), rng:NextNumber(-6, 6), rng:NextNumber(6, 42)
					tanda.Position = K:pos(x, 0.15, z)
				end
				local f = u % 1
				tanda.Transparency = f < 0.75 and 0.3 or 1
				K:aktif(bom, f > 0.45 and f < 0.8)
				bom.Position = K:pos(x, math.max(1.5, 30 - math.max(0, f - 0.45) * 114), z)
			end)
		end
		return 46, 0
	end },
	{ "Napas Naga", function(K)
		K:lantai(52, 14, HITAM, M.Basalt)
		local batu = {}
		for i = 1, 4 do
			batu[i] = { x = (i % 2 * 2 - 1) * 3.5, z = i * 11 }
			K:benda(batu[i].x, 4, batu[i].z, 6, 8, 1.5, ABU, M.Slate)
		end
		K:hias(0, 14, 56, 8, 6, 5, HIJAU)
		local mata = K:hias(0, 15, 53.3, 5, 1, 0.5, KUNING, M.Neon)
		local api = K:hias(0, 3, 52, 14, 6, 2, ORANYE, M.Neon)
		local teks = K:papan(mata, "")
		K:anim(function(t, orang)
			local f = t % 5.5
			local z = 52 - (f - 3.5) * 35
			local nyala = f >= 3.5 and z > 3
			api.Transparency = nyala and 0.2 or 1
			teks.Text = f > 2 and f < 3.5 and "SEMBUNYI!" or ""
			if not nyala then return end
			api.Position = K:pos(0, 3, z)
			for _, o in orang do
				local px, _, pz = K:lokal(o.pos)
				if pz > 3 and math.abs(pz - z) < 1.8 then
					local aman = false
					for _, b in batu do
						if math.abs(px - b.x) < 3.3 and pz < b.z and pz > b.z - 6 then aman = true end
					end
					if not aman then K:gagal(o) end
				end
			end
		end)
		return 52, 0
	end },
	{ "Menara Lava Naik", function(K)
		for i = 1, 8 do K:blok((i % 2 * 2 - 1) * 3, i * 4, i * 7 - 2, 5, 5, ABU, M.Basalt, 1) end
		K:blok(0, 32, 62, 9, 6, KUNING)
		local lava = K:bahaya(K:benda(0, -8, 30, 18, 1, 56, ORANYE, M.Neon))
		local mulai
		K:anim(function(t, orang)
			if not mulai then
				for _, o in orang do
					if K:dalam(o, 3, 4, 5, 3, 3, 5) then mulai = t end
				end
			end
			local y = mulai and -8 + (t - mulai) * 2.3 or -8
			if y > 30 then mulai, y = nil, -8 end
			lava.Position = K:pos(0, y - 0.5, 30)
		end)
		return 65, 32
	end },
}

---------------------------------------------------------------- 4. HUTAN RIMBA
TANTANGAN["Hutan Rimba"] = {
	{ "Akar Berduri", function(K)
		K:lantai(16, 8, HIJAU, M.Grass)
		K:blok(0, 0, 28, 8, 16, HIJAU, M.Grass)
		K:blok(0, 0, 48, 8, 16, HIJAU, M.Grass)
		for _, z in { 9, 25, 32, 45, 52 } do
			K:bahaya(K:benda(0, 0.6, z, 8, 1.2, 1.2, COKLAT, M.Wood))
			for x = -3, 3, 2 do K:hias(x, 1.4, z, 0.4, 1, 0.4, HIJAU) end
		end
		return 56, 0
	end },
	{ "Panjat Pohon Rambat", function(K)
		local y = 0
		for i = 1, 2 do
			local z = i * 14 - 8
			K:blok(0, y, z, 8, 6, COKLAT, M.Wood)
			local t = Instance.new("TrussPart")
			t.Anchored, t.Color, t.Size = true, HIJAU, V(2, 12, 2)
			t.Position, t.Parent = K:pos(0, y + 6, z + 4), K.m.folder
			K:hias(0, y + 4, z + 6.5, 4, 20, 2, COKLAT, M.Wood)
			y += 12
			K:blok(3, y, z + 8, 9, 7, HIJAU, M.Grass)
		end
		K:blok(0, 24, 38, 8, 8, HIJAU, M.Grass)
		return 42, 24
	end },
	{ "Teratai Hanyut", function(K)
		for i = 1, 4 do
			local p, setel = K:kendaraan(0, 0, i * 11 - 4, 7, 7, HIJAU, M.Grass, 1)
			p.Shape, p.Size = Enum.PartType.Cylinder, V(1, 7, 7)
			K:anim(function(t)
				local a = t * 0.9 * (i % 2 * 2 - 1) + i
				setel(V(math.cos(a) * 3, 0, math.sin(a) * 3), CFrame.Angles(0, 0, PI / 2))
			end)
		end
		K:hias(0, -6, 24, 20, 1, 46, Color3.fromRGB(60, 120, 130), M.Glass)
		return 43.5, 0
	end },
	{ "Jamur Kembang Kempis", function(K)
		for i = 1, 5 do
			local z = i * 9 - 3
			local p = K:cakram(0, 0, z, 6, MERAH, nil, 1)
			K:hias(0, -5, z, 1.5, 8, 1.5, PUTIH)
			K:anim(function(t)
				local d = 5 + math.sin(t * 1.6 + i * 1.3) * 3
				p.Size = V(1, d, d)
			end)
		end
		return 45.5, 0
	end },
	{ "Tanaman Pemakan", function(K)
		for i = 1, 5 do
			local z = i * 10 - 3
			local p = K:blok(0, 0, z, 7, 7, HIJAU, M.Grass)
			local kiri = K:hias(-4, 2, z, 1, 5, 7, MERAH)
			local kanan = K:hias(4, 2, z, 1, 5, 7, MERAH)
			local gigit = K:bahaya(K:benda(0, 2, z, 6, 2, 6, MERAH))
			local picu
			K:anim(function(t, orang)
				if not picu and K:siapa(p, orang) then picu = t end
				local u = picu and t - picu or 0
				local tutup = picu and u > 0.7 and u < 1.9
				K:aktif(gigit, tutup)
				if tutup then gigit.Transparency = 1 end
				local x = tutup and 0.5 or 4
				kiri.Position, kanan.Position = K:pos(-x, 2, z), K:pos(x, 2, z)
				kiri.Color = picu and KUNING or MERAH
				if u > 2.6 then picu = nil end
			end)
		end
		return 50.5, 0
	end },
	{ "Monyet Pelempar Kelapa", function(K)
		K:lantai(50, 9, COKLAT, M.Wood)
		for i = 1, 4 do
			local z, sisi = i * 11, i % 2 * 2 - 1
			K:hias(sisi * 12, 4, z, 2, 14, 2, COKLAT, M.Wood)
			K:bola(sisi * 11, 11, z, 2.5, Color3.fromRGB(150, 90, 50))
			local kelapa = K:bahaya(K:bola(sisi * 11, 10, z, 2.5, COKLAT, M.Wood))
			local tanda = K:hias(0, 0.15, z, 4, 0.2, 4, KUNING, M.Neon)
			K:anim(function(t)
				local u = (t * 0.55 + i * 0.29) % 1
				kelapa.Position = K:pos(sisi * 11 * (1 - 2 * u), 1.5 + 9 * (1 - (2 * u - 0.1) ^ 2), z)
				tanda.Transparency = u > 0.2 and u < 0.55 and 0.4 or 1
			end)
		end
		return 50, 0
	end },
	{ "Ayunan Liana", function(K)
		for i = 1, 3 do
			local z = i * 14 - 6
			local _, setel, asal = K:kendaraan(0, 0, z, 6, 6, COKLAT, M.Wood)
			local tali = K:hias(0, 8, z, 0.4, 16, 0.4, HIJAU)
			K:anim(function(t)
				local a = math.sin(t * 1.2 + i * PI) * 0.28
				local geser = V(0, 16 * (1 - math.cos(a)), 16 * math.sin(a))
				setel(geser)
				tali.CFrame = CFrame.new(asal + geser / 2 + V(0, 8, 0)) * CFrame.Angles(-a, 0, 0)
			end)
		end
		K:blok(0, 0, 50, 8, 7, HIJAU, M.Grass)
		return 53.5, 0
	end },
	{ "Pohon Tumbang", function(K)
		K:lantai(10, 10, HIJAU, M.Grass)
		for i = 0, 1 do
			local tepi = 10 + i * 24
			K:blok(0, 0, tepi + 19, 10, 10, HIJAU, M.Grass)
			local batang = K:benda(0, 7, tepi + 2.5, 4, 18, 4, COKLAT, M.Wood)
			local timpa = K:bahaya(K:benda(0, 7, tepi + 9, 5, 2, 10, MERAH))
			timpa.Transparency = 1
			local picu
			K:anim(function(t, orang)
				if not picu then
					for _, o in orang do
						if K:dalam(o, 0, 0, tepi - 3, 5, 3.5) then picu = t end
					end
				end
				local u = picu and t - picu or 0
				local f = math.clamp((u - 0.4) / 1.2, 0, 1)
				batang.CFrame = CFrame.new(K:pos(0, -2, tepi)) * CFrame.Angles(f * PI / 2, 0, 0) * CFrame.new(0, 9, 0)
				batang.CanCollide = f >= 1 or f == 0
				timpa:SetAttribute("Mati", not (f > 0.25 and f < 1))
				if u > 9 then picu = nil end
			end)
		end
		return 58, 0
	end },
	{ "Kawanan Lebah", function(K)
		K:lantai(50, 18, HIJAU, M.Grass)
		for i = 1, 4 do K:blok((i % 2 * 2 - 1) * 3.5, 9, i * 10, 11, 2, COKLAT, M.Wood, 9) end
		local sarang = V(0, 3, 46)
		local lebah = K:bahaya(K:bola(0, 3, 46, 3, KUNING, M.Neon))
		K:papan(lebah, "BZZZ", 5)
		local di = sarang
		K:anim(function(_, orang, dt)
			local tujuan, dekat = sarang, 40
			for _, o in orang do
				local x, y, z = K:lokal(o.pos)
				local jarak = (V(x, 3, z) - di).Magnitude
				if math.abs(x) < 10 and z > 6 and z < 50 and y < 14 and jarak < dekat then tujuan, dekat = V(x, 3, z), jarak end
			end
			local arah = tujuan - di
			if arah.Magnitude > 0.2 then di += arah.Unit * math.min(arah.Magnitude, 8 * dt) end
			lebah.Position = K:pos(di.X, di.Y, di.Z)
		end)
		return 50, 0
	end },
	{ "Totem Pengawas", function(K)
		K:lantai(56, 12, COKLAT, M.Mud)
		for i, c in { COKLAT, HIJAU, COKLAT } do K:hias(10, i * 4 - 2, 56, 4, 4, 4, c, M.Wood) end
		local kepala = K:hias(10, 13, 56, 5, 5, 5, KUNING, M.Wood)
		local mata = K:hias(10, 14, 53.4, 3, 1, 0.3, HITAM, M.Neon)
		local teks = K:papan(kepala, "", 12)
		K:anim(function(t, orang)
			local f = t % 5.5
			local merah = f >= 3.3
			teks.Text = merah and "DIAM!" or f > 2.6 and "AWAS..." or "JALAN"
			teks.TextColor3 = merah and MERAH or PUTIH
			mata.Color = merah and MERAH or HITAM
			if f < 3.8 then return end
			for _, o in orang do
				local v = o.root.AssemblyLinearVelocity
				if K:dalam(o, 0, 0, 29, 6, 25, 12) and V(v.X, 0, v.Z).Magnitude > 3 then K:gagal(o) end
			end
		end)
		return 56, 0
	end },
}

---------------------------------------------------------------- 5. NEGERI GULALI
TANTANGAN["Negeri Gulali"] = {
	{ "Awan Tanpa Bobot", function(K)
		for i = 1, 3 do K:blok((i % 2 * 2 - 1) * 2, 0, i * 20 - 11, 8, 7, K:w(i), M.Fabric) end
		K:hias(0, 8, 32, 16, 16, 62, K:w(2), M.ForceField).Transparency = 0.8
		K:anim(function(_, orang)
			for _, o in orang do
				if K:dalam(o, 0, -10, 32, 9, 32, 30) then K:gaya(o, V(0, G * 0.65, 0)) end
			end
		end)
		return 52.5, 0
	end },
	{ "Pita Gula Bergelombang", function(K)
		for i = 1, 24 do
			local p = K:blok(0, 0, i * 2 + 2, 5, 2, K:w(i), nil, 1)
			local asal = p.Position
			K:anim(function(t) p.Position = asal + V(0, math.sin(t * 2 - i * 0.45) * 2.2, 0) end)
		end
		return 51, 0
	end },
	{ "Jungkat-Jungkit Kapas", function(K)
		for i = 0, 1 do
			local z = 17 + i * 30
			local papan = K:blok(0, 0, z, 7, 26, K:w(i + 1), M.Fabric)
			K:hias(0, -4, z, 7, 5, 3, K:w(i + 3))
			local pusat, sudut = papan.Position, -0.22
			K:anim(function(_, orang, dt)
				local berat = 0
				for _, o in orang do
					if K:di(papan, o.pos) then berat += math.clamp((o.pos.Z - pusat.Z) / 4, -1, 1) end
				end
				local tujuan = math.abs(berat) < 0.1 and -0.22 or math.clamp(berat, -1, 1) * 0.22
				sudut += math.clamp(tujuan - sudut, -0.5 * dt, 0.5 * dt)
				papan.CFrame = CFrame.new(pusat) * CFrame.Angles(sudut, 0, 0)
			end)
		end
		return 60, 0
	end },
	{ "Jembatan Angin", function(K)
		local ruas = {}
		for i = 1, 8 do
			local z, teduh = i * 6 + 0.5, i % 3 == 0
			ruas[i] = { p = K:blok(0, 0, z, 5, 6, K:w(i), M.Fabric), teduh = teduh }
			if teduh then K:hias(-4, 3, z, 1, 6, 6, PUTIH, M.Fabric); K:hias(4, 3, z, 1, 6, 6, PUTIH, M.Fabric) end
		end
		local angin = {}
		for i = 1, 6 do angin[i] = K:hias(0, 3, i * 8, 3, 0.2, 0.2, PUTIH, M.Neon) end
		K:anim(function(t)
			local f = t % 6
			local v = f < 2.5 and 9 or f < 3 and 0 or f < 5.5 and -9 or 0
			for _, r in ruas do r.p.AssemblyLinearVelocity = V(r.teduh and 0 or v, 0, 0) end
			for i, a in angin do a.Position = K:pos((t * v * 2 + i * 7) % 24 - 12, 2 + i % 3, i * 8) end
		end)
		return 51.5, 0
	end },
	{ "Balon Udara", function(K)
		for i = 1, 2 do
			local z, dasar = i * 20 - 12, (i - 1) * 12
			local p, setel = K:kendaraan(0, dasar, z, 8, 8, COKLAT, M.WoodPlanks)
			local balon = K:bola(0, dasar + 12, z, 6, K:w(i), M.Fabric)
			local naik = 0
			K:anim(function(_, orang, dt)
				naik = math.clamp(naik + (K:siapa(p, orang) and 4 or -5) * dt, 0, 12)
				setel(V(0, naik, 0))
				balon.Position = K:pos(0, dasar + 12 + naik, z)
			end)
			K:blok(0, dasar + 12, z + 9, 9, 6, K:w(i + 2), M.Fabric)
		end
		return 40, 24
	end },
	{ "Portal Gulali", function(K)
		local rng = Random.new()
		for i = 0, 3 do K:blok(0, 0, i * 20 + 8, 18, 9, K:w(i + 1), M.Fabric) end
		for i = 0, 2 do
			local z, benar = i * 20 + 11, rng:NextInteger(1, 3)
			for k = 1, 3 do
				local x = (k - 2) * 6
				K:hias(x, 3.5, z, 4, 6, 0.5, K:w(k + i), M.ForceField)
				K:anim(function(_, orang)
					for _, o in orang do
						if K:dalam(o, x, 0, z, 2, 1.5, 7) then
							if k == benar then K:pindah(o, 0, 0, i * 20 + 26) else K:pindah(o, 0, 0, 6) end
						end
					end
				end)
			end
		end
		return 72.5, 0
	end },
	{ "Jalan Gula Tumbuh", function(K)
		local titik = { { 0, 6 }, { 0, 10 }, { 4, 10 }, { 8, 10 }, { 8, 14 }, { 8, 18 }, { 4, 18 }, { 0, 18 }, { -4, 18 },
			{ -8, 18 }, { -8, 22 }, { -8, 26 }, { -4, 26 }, { 0, 26 }, { 0, 30 }, { 0, 34 }, { 0, 38 } }
		K:blok(0, 0, 3.5, 8, 2, PUTIH)
		for i, c in titik do
			local p = K:blok(c[1], 0, c[2], 4, 4, K:w(i), M.Fabric, 1)
			K:ada(p, false, 1)
			K:bola(c[1], 3, c[2], 0.5, KUNING, M.Neon)
			K:anim(function(_, orang)
				local dekat = false
				for _, o in orang do
					local d = o.pos - p.Position
					if V(d.X, 0, d.Z).Magnitude < 6.5 then dekat = true end
				end
				K:ada(p, dekat, 1)
			end)
		end
		return 40, 0
	end },
	{ "Kincir Kapas", function(K)
		K:lantai(44, 8, K:w(2), M.Fabric)
		for i = 1, 2 do
			local z = i * 15 - 1
			for n = 1, 2 do
				local lengan = K:bahaya(K:benda(0, 9, z, 17, 2, 1, K:w(n + i), M.Fabric))
				K:anim(function(t)
					lengan.CFrame = CFrame.new(K:pos(0, 9, z)) * CFrame.Angles(0, 0, t * 0.9 * (i * 2 - 3) + n * PI / 2)
				end)
			end
		end
		return 44, 0
	end },
	{ "Tiga Kristal Gula", function(K)
		K:lantai(20, 10, K:w(1), M.Fabric)
		K:blok(0, 0, 35, 10, 30, K:w(2), M.Fabric)
		local kristal = { { -13, 9 }, { 13, 18 }, { -13, 33 } }
		local punya = {}
		for i, c in kristal do
			K:blok(c[1], 0, c[2], 5, 5, K:w(i + 2))
			K:blok(c[1] / 2 + (c[1] > 0 and 1 or -1), -0.1, c[2], 5.5, 1.5, PUTIH)
			local k = K:hias(c[1], 2.5, c[2], 1.5, 3, 1.5, KUNING, M.Neon)
			K:anim(function(t) k.CFrame = CFrame.new(K:pos(c[1], 2.5, c[2])) * CFrame.Angles(0, t * 2, 0.5) end)
		end
		local gerbang = K:benda(0, 8, 42, 14, 16, 1, PUTIH, M.ForceField)
		K:papan(gerbang, "KUMPULKAN 3 KRISTAL", 12)
		local buka = 0
		K:anim(function(t, orang)
			for _, o in orang do
				punya[o.p] = punya[o.p] or {}
				local jumlah = 0
				for i, c in kristal do
					if K:dalam(o, c[1], 0, c[2], 2.5, 2.5) then punya[o.p][i] = true end
					if punya[o.p][i] then jumlah += 1 end
				end
				K:tulis(o, "Kristal " .. jumlah .. "/3")
				if jumlah == 3 and K:dalam(o, 0, 0, 39, 7, 4, 14) then buka = t + 4 end
			end
			K:ada(gerbang, t > buka)
		end)
		return 50, 0
	end },
	{ "Awan Petir", function(K)
		K:lantai(56, 12, ABU, M.Fabric)
		local awan = K:hias(0, 16, 30, 10, 4, 8, ABU, M.Fabric)
		local tanda = K:hias(0, 0.15, 30, 5, 0.2, 5, KUNING, M.Neon)
		local petir = K:bahaya(K:benda(0, 8, 30, 4, 16, 4, KUNING, M.Neon))
		local siklus, x, z = -1, 0, 30
		K:anim(function(t, orang)
			local u = t / 2
			local f = u % 1
			if math.floor(u) ~= siklus then
				siklus = math.floor(u)
				local calon = {}
				for _, o in orang do
					local px, _, pz = K:lokal(o.pos)
					if pz > 5 and pz < 55 and math.abs(px) < 7 then table.insert(calon, { px, pz }) end
				end
				local c = calon[siklus % math.max(1, #calon) + 1]
				x, z = c and c[1] or math.sin(siklus) * 4, c and c[2] or 10 + siklus * 13 % 42
				tanda.Position = K:pos(x, 0.15, z)
				petir.Position = K:pos(x, 8, z)
			end
			awan.Position = K:pos(x, 16, z)
			tanda.Transparency = f < 0.55 and 0.3 or 1
			K:aktif(petir, f > 0.55 and f < 0.75)
		end)
		return 56, 0
	end },
}

---------------------------------------------------------------- 6. NEON MALAM
TANTANGAN["Neon Malam"] = {
	{ "Laser Berurutan", function(K)
		K:lantai(48, 10, HITAM)
		for i = 1, 5 do
			local z = i * 8 + 1
			K:hias(-5.5, 3.5, z, 1, 7, 1, ABU, M.Metal)
			K:hias(5.5, 3.5, z, 1, 7, 1, ABU, M.Metal)
			local sinar = {}
			for n = 1, 3 do sinar[n] = K:bahaya(K:benda(0, n * 2 - 1, z, 10, 0.4, 0.4, K:w(i), M.Neon)) end
			K:anim(function(t)
				for _, s in sinar do K:aktif(s, (t - i * 0.45) % 2.8 < 1.1) end
			end)
		end
		return 48, 0
	end },
	{ "Pacu Neon", function(K)
		for i = 0, 2 do
			local z = i * 32
			K:blok(0, 0, z + 10, 7, 14, HITAM)
			local pad = K:blok(0, 0.1, z + 8, 6, 8, K:w(i + 1), M.Neon, 0.2)
			pad.CanCollide = false
			K:anim(function(_, orang)
				for _, o in orang do
					if K:dalam(o, 0, -6, z + 22, 6, 18, 26) then o.lari = 42 end
				end
			end)
			for n = -1, 1 do K:hias(0, 0.3, z + 8 + n * 2.5, 3, 0.1, 0.6, PUTIH, M.Neon) end
		end
		K:blok(0, 0, 103, 9, 8, HITAM)
		return 107, 0
	end },
	{ "Ubin Ritme", function(K)
		for i = 1, 8 do
			local p = K:blok((i % 2 * 2 - 1) * 2, 0, i * 6.5 - 1, 5, 5, i % 2 == 0 and K:w(1) or K:w(2), M.Neon, 0.8)
			K:anim(function(t) K:ada(p, (t + i % 2 * 1.2) % 2.4 < 1.7) end)
		end
		return 53.5, 0
	end },
	{ "Saklar Dua Warna", function(K)
		local merah = true
		local jembatan = {}
		local tunggu = 0
		for i = 0, 3 do
			local z = i * 20 + 7
			K:blok(0, 0, z, 10, 8, HITAM)
			if i < 3 then
				local tombol = K:cakram(3.5, 0.3, z, 2.5, KUNING, M.Neon, 0.3)
				K:anim(function(t, orang)
					tombol.Color = merah and MERAH or Color3.fromRGB(30, 120, 255)
					for _, o in orang do
						if t > tunggu and K:dalam(o, 3.5, 0, z, 1.6, 1.6) then merah, tunggu = not merah, t + 1.5 end
					end
				end)
				jembatan[i + 1] = K:blok(-1, 0, z + 10, 4, 12, i % 2 == 0 and MERAH or Color3.fromRGB(30, 120, 255), M.Neon, 0.6)
			end
		end
		K:anim(function()
			for i, p in jembatan do K:ada(p, (i % 2 == 1) == merah) end
		end)
		return 71, 0
	end },
	{ "Lalu Lintas Cahaya", function(K)
		K:lantai(52, 14, HITAM)
		for i = 1, 5 do
			local z, arah = i * 9 + 1, i % 2 * 2 - 1
			local garis = K:hias(0, 0.1, z, 14, 0.1, 3, K:w(i), M.Neon)
			local motor = K:bahaya(K:benda(30, 1.5, z, 7, 3, 2, K:w(i), M.Neon))
			K:anim(function(t)
				local u = (t * (0.38 + i * 0.03) + i * 0.41) % 1
				motor.Position = K:pos(arah * (u * 70 - 35), 1.5, z)
				garis.Transparency = u > 0.15 and u < 0.45 and 0.2 or 0.9
			end)
		end
		return 52, 0
	end },
	{ "Dinding Hologram", function(K)
		K:lantai(46, 18, HITAM)
		for i = 1, 4 do
			local panel = {}
			for k = 1, 3 do panel[k] = K:benda((k - 2) * 6, 6, i * 10, 6, 12, 1, K:w(i), M.ForceField) end
			K:anim(function(t)
				local u = t / 2.5 + i * 0.3
				local tembus = (math.floor(u) * 5 + i) % 3 + 1
				for k, p in panel do
					p.CanCollide = k ~= tembus
					p.Transparency = (k == tembus and u % 0.2 < 0.1) and 0.6 or 0
				end
			end)
		end
		return 46, 0
	end },
	{ "Sandi Empat Tombol", function(K)
		K:blok(0, 0, 14, 20, 22, HITAM)
		local letak = { { -7, 8 }, { 7, 20 }, { 7, 8 }, { -7, 20 } }
		local maju = {}
		for n, c in letak do
			local tombol = K:cakram(c[1], 0.3, c[2], 3.5, K:w(n), M.Neon, 0.3)
			K:papan(tombol, tostring(n), 3)
		end
		local jembatan = K:blok(0, 0, 37, 5, 24, K:w(1), M.Neon, 0.6)
		K:blok(0, 0, 53, 9, 8, HITAM)
		local buka = 0
		K:anim(function(t, orang)
			for _, o in orang do
				local n = maju[o.p] or 1
				for k, c in letak do
					if K:dalam(o, c[1], 0, c[2], 2, 2) then
						if k == n then n += 1 elseif k > n then n = 1 end
					end
				end
				if n > 4 then buka, n = t + 10, 1 end
				maju[o.p] = n
				K:tulis(o, "Injak tombol " .. n)
			end
			K:ada(jembatan, t < buka, 0.9)
		end)
		return 57, 0
	end },
	{ "Konsol Jembatan", function(K)
		K:blok(0, 0, 9, 24, 12, HITAM)
		local garis = K:hias(0, 0.1, 6, 24, 0.1, 6, K:w(1), M.Neon)
		garis.Transparency = 0.5
		K:papan(garis, "JALAN DI SINI UNTUK MENGGESER", 14)
		local potong = K:blok(0, 0, 24, 6, 12, K:w(2), M.Neon)
		K:blok(10, 0, 40, 8, 10, HITAM)
		local x = -6
		K:anim(function(_, orang, dt)
			local tujuan = x
			for _, o in orang do
				if K:dalam(o, 0, 0, 6, 12, 3) then tujuan = math.clamp(K:lokal(o.pos), -5, 5) * 2.2 end
			end
			x += math.clamp(tujuan - x, -10 * dt, 10 * dt)
			potong.Position = K:pos(x, -0.75, 24)
		end)
		K:blok(3, 0, 50, 10, 6, HITAM)
		return 53, 0
	end },
	{ "Prisma Putar", function(K)
		for i = 1, 4 do
			local p = K:blok(0, 0, i * 13 - 3, 4, 12, K:w(i), M.Neon, 1)
			local pusat = p.Position
			K:anim(function(t)
				local u = t / 2.6 + i * 0.5
				local sudut = (math.floor(u) + math.clamp((u % 1 - 0.75) * 4, 0, 1)) * PI / 2
				p.CFrame = CFrame.new(pusat) * CFrame.Angles(0, sudut, 0)
			end)
		end
		return 55, 0
	end },
	{ "Jejak Memori", function(K)
		local rng = Random.new()
		local jalur = rng:NextInteger(1, 4)
		local benar = {}
		for baris = 1, 7 do
			local baru = math.clamp(jalur + rng:NextInteger(-1, 1), 1, 4)
			for k = 1, 4 do
				local p = K:blok((k - 2.5) * 5, 0, baris * 5 + 1.5, 4.8, 5, HITAM)
				local ya = k == jalur or k == baru
				p.CanCollide = ya
				if ya then table.insert(benar, p) end
			end
			jalur = baru
		end
		K:anim(function(t)
			for _, p in benar do
				local lihat = t % 9 < 2.5
				p.Color = lihat and K:w(1) or HITAM
				p.Material = lihat and M.Neon or M.SmoothPlastic
			end
		end)
		return 39, 0
	end },
}

---------------------------------------------------------------- 7. GURUN EMAS
local PASIR, EMAS = Color3.fromRGB(230, 196, 120), Color3.fromRGB(245, 190, 40)
TANTANGAN["Gurun Emas"] = {
	{ "Pasir Hisap", function(K)
		K:lantai(52, 14, Color3.fromRGB(180, 140, 80), M.Sand)
		local batu = {}
		for i = 1, 4 do batu[i] = K:blok((i % 2 * 2 - 1) * 2.5, 0.8, i * 11 + 1, 5, 4, ABU, M.Sandstone, 0.8) end
		local lama = {}
		K:anim(function(_, orang, dt)
			for _, o in orang do
				local _, y, z = K:lokal(o.pos)
				local diBatu = false
				for _, b in batu do
					if K:di(b, o.pos) then diBatu = true end
				end
				if not diBatu and z > 3 and z < 52 and y > 0 then
					lama[o.p] = (lama[o.p] or 0) + (y < 4 and dt or 0)
					o.lari, o.lompat = 8, 5
					K:tulis(o, "Tenggelam! Cari batu")
					if lama[o.p] > 2.5 then lama[o.p] = 0; K:gagal(o) end
				else
					lama[o.p] = 0
				end
			end
		end)
		return 52, 0
	end },
	{ "Jam Pasir", function(K)
		for i = 1, 5 do
			local _, setel = K:kendaraan(0, 0, i * 8.5 - 2, 6, 6, i % 2 == 0 and PASIR or EMAS, M.Sandstone)
			K:anim(function(t) setel(V(0, (math.sin(t * 1.1) * (i % 2 * 2 - 1) + 1) * 3, 0)) end)
			K:hias(0, -9, i * 8.5 - 2, 2, 14, 2, PASIR, M.Sand)
		end
		return 43.5, 0
	end },
	{ "Teka-Teki Sphinx", function(K)
		K:lantai(34, 18, PASIR, M.Sandstone)
		K:hias(13, 5, 24, 5, 10, 8, EMAS, M.Sandstone)
		local tanya = K:papan(K:hias(0, 13, 22, 1, 1, 1, EMAS), "", 16)
		local pintu, label = {}, {}
		for k = 1, 3 do
			pintu[k] = K:benda((k - 2) * 6, 6, 22, 6, 12, 1, K:w(k), M.Sandstone)
			label[k] = K:papan(K:hias((k - 2) * 6, 3, 21, 0.5, 0.5, 0.5, EMAS), "", 4)
		end
		local lalu
		K:anim(function(t)
			local n = math.floor(t / 12)
			if n == lalu then return end
			lalu = n
			local rng = Random.new(n)
			local a, b, benar = rng:NextInteger(3, 12), rng:NextInteger(3, 12), rng:NextInteger(1, 3)
			tanya.Text = a .. " + " .. b .. " = ?"
			for k, p in pintu do
				p.CanCollide, p.Transparency = k ~= benar, 0
				label[k].Text = tostring(a + b + (k - benar) * 2)
			end
		end)
		return 34, 0
	end },
	{ "Kalajengking Patroli", function(K)
		K:lantai(52, 16, PASIR, M.Sand)
		for i = 1, 3 do
			local badan = K:bahaya(K:benda(0, 1, i * 14, 3, 1.6, 3, COKLAT))
			local ekor = K:hias(0, 2.5, i * 14, 0.8, 2, 0.8, MERAH)
			K:anim(function(t)
				local u = (t * 0.22 + i * 0.3) % 1 * 4
				local f = u % 1
				local x, z
				if u < 1 then x, z = -6 + 12 * f, -4
				elseif u < 2 then x, z = 6, -4 + 8 * f
				elseif u < 3 then x, z = 6 - 12 * f, 4
				else x, z = -6, 4 - 8 * f end
				badan.Position = K:pos(x, 1, i * 14 + z)
				ekor.Position = K:pos(x, 2.5, i * 14 + z - 1)
			end)
		end
		return 52, 0
	end },
	{ "Gerbang Tuas", function(K)
		K:lantai(18, 12, PASIR, M.Sandstone)
		K:blok(0, 0, 29, 12, 14, PASIR, M.Sandstone)
		K:blok(0, 0, 48, 12, 14, PASIR, M.Sandstone)
		K:blok(0, 2, 29, 12, 1.5, ABU, M.Sandstone, 2)
		local tuas = K:hias(-4, 1.5, 7, 0.8, 4, 0.8, EMAS, M.Metal)
		local plat = K:blok(-4, 0.2, 7, 3, 3, MERAH, nil, 0.2)
		K:papan(plat, "TUAS", 4)
		local gerbang = K:benda(0, 7, 50, 12, 14, 1, EMAS, M.Metal)
		local buka = 0
		K:anim(function(t, orang)
			if K:siapa(plat, orang) then buka = t + 5 end
			K:ada(gerbang, t > buka)
			tuas.CFrame = CFrame.new(K:pos(-4, 1.5, 7)) * CFrame.Angles(t < buka and 0.7 or -0.7, 0, 0)
		end)
		return 55, 0
	end },
	{ "Jebakan Panah", function(K)
		K:lantai(50, 12, PASIR, M.Sandstone)
		for i = 1, 4 do
			local z, sisi = i * 11, i % 2 * 2 - 1
			K:hias(sisi * 8, 3, z, 2, 6, 5, COKLAT, M.Sandstone)
			local plat = K:blok(0, 0.15, z, 8, 3, Color3.fromRGB(190, 150, 90), nil, 0.15)
			local panah = K:bahaya(K:benda(sisi * 8, 2, z, 4, 0.6, 2.5, MERAH, M.Metal))
			local picu
			K:anim(function(t, orang)
				if not picu and K:siapa(plat, orang) then picu = t end
				local u = picu and t - picu - 0.35 or -1
				K:aktif(panah, u > 0 and u < 0.8)
				panah.Position = K:pos(sisi * (8 - math.max(0, u) * 22), 2, z)
				if u > 2 then picu = nil end
			end)
		end
		return 50, 0
	end },
	{ "Terik Matahari", function(K)
		K:lantai(76, 12, PASIR, M.Sand)
		local teduh, posisi = { 22, 48 }, { 22, 48 }
		local awan = {}
		for i, z in teduh do awan[i] = K:hias(0, 9, z, 12, 1, 8, PUTIH, M.Fabric) end
		K:anim(function(t)
			for i, z in teduh do
				posisi[i] = z + math.sin(t * 0.7 + i * 2) * 5
				awan[i].Position = K:pos(0, 9, posisi[i])
			end
		end)
		local panas = {}
		K:anim(function(_, orang, dt)
			for _, o in orang do
				local x, _, z = K:lokal(o.pos)
				local h = panas[o.p] or 0
				if z > 3 and z < 76 and math.abs(x) < 8 then
					local di = false
					for _, tz in posisi do
						if math.abs(z - tz) < 4 then di = true end
					end
					h = math.max(0, h + (di and -2 or 1) * dt)
					o.lari = 12
					K:tulis(o, "Panas " .. math.floor(math.min(h / 2.6, 1) * 100) .. "%")
				else
					h = 0
				end
				if h > 2.6 then h = 0; K:gagal(o) end
				panas[o.p] = h
			end
		end)
		return 76, 0
	end },
	{ "Karpet Terbang", function(K)
		local karpet, setel = K:kendaraan(0, 0, 8, 7, 9, MERAH, M.Fabric, 1)
		K:blok(0, 0, 60, 10, 10, PASIR, M.Sandstone)
		for i = 1, 2 do
			local z = 16 + i * 11
			K:bahaya(K:benda(0, 0.8, z, 7, 1.2, 1.2, EMAS, M.Metal))
		end
		local maju, kosong = 0, 0
		K:anim(function(_, orang, dt)
			local ada = false
			for _, o in orang do
				if K:dalam(o, 0, -1, 8 + maju, 5, 6, 14) then ada = true end
			end
			kosong = ada and 0 or kosong + dt
			if ada then maju = math.min(42, maju + 7 * dt) elseif kosong > 1.5 then maju = math.max(0, maju - 14 * dt) end
			setel(V(0, 0, maju))
			karpet.Color = ada and MERAH or Color3.fromRGB(150, 60, 160)
		end)
		return 65, 0
	end },
	{ "Tornado Pasir", function(K)
		K:lantai(52, 20, PASIR, M.Sand)
		local rng = Random.new()
		for i = 1, 3 do
			local bagian = {}
			for n, d in { 2, 3.5, 5 } do bagian[n] = K:hias(0, n * 3 - 1.5, i * 14, d, 3, d, COKLAT, M.ForceField) end
			K:anim(function(t, orang)
				local x, z = math.sin(t * 0.9 + i * 2) * 7, i * 13 + math.sin(t * 0.6 + i) * 5
				for n, p in bagian do p.CFrame = CFrame.new(K:pos(x, n * 3 - 1.5, z)) * CFrame.Angles(0, t * 8 + n, 0) end
				for _, o in orang do
					if K:dalam(o, x, 0, z, 2.2, 2.2, 8) then K:pindah(o, rng:NextNumber(-8, 8), 10, rng:NextNumber(6, 24)) end
				end
			end)
		end
		return 52, 0
	end },
	{ "Batu Penggiling", function(K)
		K:lantai(62, 8, PASIR, M.Sandstone)
		for _, c in { { -1, 18 }, { 1, 32 }, { -1, 46 } } do
			K:blok(c[1] * 7, 0, c[2], 6, 6, EMAS, M.Sandstone)
		end
		local roda = K:hias(0, 5, 70, 8, 10, 10, ABU, M.Slate)
		roda.Shape = Enum.PartType.Cylinder
		local kena = K:bahaya(K:benda(0, 3.5, 70, 8, 7, 5, ABU))
		kena.Transparency = 1
		K:anim(function(t)
			local f = t % 7.5
			local z = f < 4 and 60 - f * 15 or 60
			roda.CFrame = CFrame.new(K:pos(0, f < 4 and 5 or 22, z)) * CFrame.Angles(-t * 5, 0, 0)
			kena.Position = K:pos(0, 3.5, z)
			kena:SetAttribute("Mati", f >= 4 or z < 7)
		end)
		return 62, 0
	end },
}

---------------------------------------------------------------- 8. SALJU KRISTAL
TANTANGAN["Salju Kristal"] = {
	{ "Es Licin", function(K)
		for i = 1, 3 do K:es(K:blok((i % 2 * 2 - 1) * 2.5, 0, i * 17 - 7, 7, 13, ES)) end
		return 50.5, 0
	end },
	{ "Pencair Dinding Es", function(K)
		K:lantai(48, 10, PUTIH, M.Snow)
		for i = 1, 3 do
			local z = i * 14
			local api = K:cakram(0, 0.2, z - 5, 4, COKLAT, M.Wood, 0.2)
			local nyala = K:bola(0, 1, z - 5, 1.2, ORANYE, M.Neon)
			local tembok = K:benda(0, 6, z, 10, 12, 2, ES, M.Ice)
			local panas, cair = 0, 0
			K:anim(function(t, orang, dt)
				local ada = false
				for _, o in orang do
					if K:dalam(o, 0, 0, z - 5, 2.5, 2.5) then ada = true end
				end
				panas = math.max(0, panas + (ada and dt or -dt))
				if panas > 1.8 then cair, panas = t + 6, 0 end
				K:ada(tembok, t > cair)
				if t > cair then tembok.Transparency = panas / 3 end
				api.Color = ada and ORANYE or COKLAT
				nyala.Size = Vector3.one * (1.2 + panas)
			end)
		end
		return 48, 0
	end },
	{ "Konvoi Penguin", function(K)
		K:hias(0, -8, 36, 18, 1, 60, ES, M.Glass)
		for i = 1, 4 do
			local p, setel = K:kendaraan(0, 0, 9, 6, 8, HITAM)
			local dulu = 0
			K:anim(function(t)
				local u = (t * 7 + i * 14) % 56
				setel(V(0, 0, u))
				if u < dulu then p.CFrame = CFrame.new(K:pos(0, -0.75, 9)) end
				dulu = u
			end)
		end
		K:blok(0, 0, 74, 10, 8, PUTIH, M.Snow)
		return 78, 0
	end },
	{ "Jembatan Aurora", function(K)
		for i = 1, 18 do
			local p = K:blok(0, 0, i * 3 + 2.5, 5, 3, Color3.fromHSV(0.35 + i * 0.02, 0.6, 1), M.Neon, 0.6)
			K:anim(function(t) K:ada(p, (t * 6 - i * 3) % 30 < 18, 0.88) end)
		end
		return 58, 0
	end },
	{ "Es Tipis", function(K)
		K:hias(0, -6, 30, 18, 1, 54, Color3.fromRGB(40, 100, 180), M.Glass)
		for baris = 1, 10 do
			for k = 1, 3 do
				local p = K:blok((k - 2) * 4.6, 0, baris * 4.6 + 2, 4.4, 4.4, ES, M.Ice, 0.6)
				local diam, pecah = 0, 0
				K:anim(function(t, orang, dt)
					local o = K:siapa(p, orang)
					local v = o and o.root.AssemblyLinearVelocity
					diam = (v and V(v.X, 0, v.Z).Magnitude < 5) and diam + dt or 0
					if diam > 0.45 then pecah, diam = t + 3, 0 end
					K:ada(p, t > pecah, 1)
					if t > pecah then p.Color = diam > 0.2 and PUTIH or ES end
				end)
			end
		end
		return 50.5, 0
	end },
	{ "Stalaktit Jatuh", function(K)
		K:lantai(52, 10, PUTIH, M.Snow)
		for i = 1, 8 do
			local x, z = (i % 3 - 1) * 3, i * 5.5 + 3
			local es = K:bahaya(K:benda(x, 16, z, 2.5, 6, 2.5, ES, M.Ice))
			local picu
			K:anim(function(t, orang)
				if not picu then
					for _, o in orang do
						if K:dalam(o, x, 0, z - 3, 2.5, 4, 8) then picu = t end
					end
				end
				local u = picu and t - picu or 0
				local jatuh = math.max(0, u - 0.3) * 30
				es.Position = K:pos(x + (u > 0 and u < 0.3 and math.sin(u * 60) * 0.3 or 0), math.max(3, 16 - jatuh), z)
				es:SetAttribute("Mati", jatuh <= 0 or jatuh > 16)
				if u > 3 then picu = nil end
			end)
		end
		return 52, 0
	end },
	{ "Perang Bola Salju", function(K)
		K:lantai(48, 6, ES, M.Ice)
		for i = 1, 4 do
			local z, sisi = i * 10 + 1, i % 2 * 2 - 1
			K:bola(sisi * 16, 2, z, 4, PUTIH, M.Snow)
			K:bola(sisi * 16, 5, z, 2.5, PUTIH, M.Snow)
			local bola = K:bola(sisi * 15, 3, z, 2.5, PUTIH, M.Snow)
			K:anim(function(t, orang)
				local x = sisi * (15 - (t * 16 + i * 13) % 34)
				bola.Position = K:pos(x, 3, z)
				for _, o in orang do
					if (o.pos - bola.Position).Magnitude < 2.5 then
						local px, py, pz = K:lokal(o.pos)
						K:pindah(o, px - sisi * 7, py - 3, pz)
					end
				end
			end)
		end
		return 48, 0
	end },
	{ "Slalom Bendera", function(K)
		local a, b = K:pos(0, 0, 2), K:pos(0, -9, 60)
		local lereng = K:es(K:benda(0, -4, 31, 22, 1.5, (b - a).Magnitude, ES))
		lereng.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.75, 0)
		K:blok(0, -9, 66, 22, 12, PUTIH, M.Snow)
		local gerbang = { { -6, 16 }, { 6, 32 }, { -6, 48 } }
		for i, g in gerbang do
			local y = -9 * (g[2] - 2) / 58
			for _, dx in { -4, 4 } do K:hias(g[1] + dx, y + 4, g[2], 0.6, 8, 0.6, MERAH) end
			K:papan(K:hias(g[1], y + 6, g[2], 8, 1, 0.3, MERAH), tostring(i), 3)
		end
		local lewat = {}
		K:anim(function(_, orang)
			for _, o in orang do
				local x, _, z = K:lokal(o.pos)
				if z < 6 or z > 72 then lewat[o.p] = 0 continue end
				local n = lewat[o.p] or 0
				local g = gerbang[n + 1]
				if g and math.abs(z - g[2]) < 2.5 and math.abs(x - g[1]) < 4.5 then n += 1 end
				lewat[o.p] = n
				K:tulis(o, "Gerbang " .. n .. "/3")
				if n < 3 and z > 62 then lewat[o.p] = 0; K:gagal(o) end
			end
		end)
		return 72, -9
	end },
	{ "Gelombang Kristal", function(K)
		K:cakram(0, 0, 25, 44, PUTIH, M.Snow)
		K:benda(14, 5, 25, 3, 10, 3, ES, M.Neon)
		local titik = {}
		for i = 1, 48 do titik[i] = K:hias(0, 0.8, 25, 1.8, 1.4, 1.8, ES, M.Neon) end
		K:anim(function(t, orang)
			local r = (t % 2.6) * 16
			local pusat = K:pos(14, 0, 25)
			for i, p in titik do
				local a = i / 48 * PI * 2
				local q = pusat + V(math.cos(a) * r, 0.8, math.sin(a) * r)
				p.Position = q
				p.Transparency = (q - K:pos(0, 0.8, 25)).Magnitude < 23 and 0.1 or 1
			end
			for _, o in orang do
				local x, y, z = K:lokal(o.pos)
				local jarak = math.sqrt((x - 14) ^ 2 + (z - 25) ^ 2)
				if x * x + (z - 25) ^ 2 < 484 and y < 4.3 and y > 0 and math.abs(jarak - r) < 1 then K:gagal(o) end
			end
		end)
		return 47, 0
	end },
	{ "Igloo Berputar", function(K)
		K:cakram(0, 0, 19, 30, PUTIH, M.Snow)
		local dinding = {}
		for i = 3, 14 do dinding[i] = K:bahaya(K:benda(0, 4, 19, 6.5, 8, 1, ES, M.Ice)) end
		K:anim(function(t)
			for i, p in dinding do
				local a = t * 0.55 + i / 14 * PI * 2
				p.CFrame = CFrame.new(K:pos(0, 4, 19)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 14)
			end
		end)
		K:bola(0, 1.5, 19, 3, ES, M.Neon)
		return 34, 0
	end },
}

---------------------------------------------------------------- 9. PABRIK MAINAN
TANTANGAN["Pabrik Mainan"] = {
	{ "Ban Berjalan", function(K)
		for i, v in { V(9, 0, 0), V(0, 0, -9), V(-9, 0, 0), V(0, 0, -11) } do
			local z = i * 14 - 4
			local ban = K:blok(0, 0, z, 9, 11, HITAM, M.DiamondPlate)
			ban.AssemblyLinearVelocity = v
			local tanda = {}
			for n = 1, 3 do tanda[n] = K:hias(0, 0.1, z, v.X ~= 0 and 0.6 or 6, 0.1, v.X ~= 0 and 6 or 0.6, KUNING, M.Neon) end
			K:anim(function(t)
				for n, p in tanda do
					local u = (t * 0.6 + n / 3) % 1 - 0.5
					p.Position = K:pos(v.X ~= 0 and u * 8 * math.sign(v.X) or 0, 0.1, z + (v.Z ~= 0 and -u * 10 or 0))
				end
			end)
		end
		return 57.5, 0
	end },
	{ "Piston Pijakan", function(K)
		for i = 1, 5 do
			local z, sisi = i * 8, i % 2 * 2 - 1
			K:hias(sisi * 16, -1, z, 4, 6, 6, ABU, M.Metal)
			local _, setel = K:kendaraan(sisi * 11, 0, z, 6, 6, K:w(i), M.Metal)
			local batang = K:hias(sisi * 14, -1.5, z, 5, 1, 1, PUTIH, M.Metal)
			K:anim(function(t)
				local u = math.clamp(math.sin(t * 1.2 + i * 0.9) * 1.8, -1, 1) * 0.5 + 0.5
				setel(V(-sisi * 11 * u, 0, 0))
				batang.Position = K:pos(sisi * (14 - 5.5 * u), -1.5, z)
			end)
		end
		return 43, 0
	end },
	{ "Roda Gigi", function(K)
		for i = 1, 4 do
			local x, z, arah = (i % 2 * 2 - 1) * 2, i * 12 - 4, i % 2 * 2 - 1
			local p, setel = K:kendaraan(x, 0, z, 10, 10, K:w(i), M.Metal, 1)
			p.Shape, p.Size = Enum.PartType.Cylinder, V(1, 10, 10)
			local gigi = {}
			for n = 1, 8 do gigi[n] = K:hias(x, -0.5, z, 1.5, 1, 1.5, K:w(i), M.Metal) end
			K:anim(function(t)
				local a = t * 0.8 * arah
				setel(Vector3.zero, CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, PI / 2))
				for n, g in gigi do
					local b = a + n * PI / 4
					g.CFrame = CFrame.new(K:pos(x + math.cos(b) * 5.4, -0.5, z - math.sin(b) * 5.4)) * CFrame.Angles(0, b, 0)
				end
			end)
		end
		return 49, 0
	end },
	{ "Derek Pengangkut", function(K)
		local _, setel = K:kendaraan(0, 0, 8, 8, 8, KUNING, M.DiamondPlate)
		local kabel = K:hias(0, 8, 8, 0.4, 16, 0.4, HITAM)
		K:hias(0, 30, 24, 2, 2, 40, MERAH, M.Metal)
		K:blok(0, 0, 46, 10, 10, ABU, M.Metal)
		K:bahaya(K:benda(0, 13, 22, 10, 1, 1, MERAH, M.Neon))
		-- {detik, z, tinggi}
		local rute = { { 0, 0, 0 }, { 2, 0, 0 }, { 4, 0, 12 }, { 7, 28, 12 }, { 9, 28, 0 }, { 11, 28, 0 }, { 13, 28, 12 }, { 16, 0, 12 }, { 18, 0, 0 } }
		K:anim(function(t)
			local f = t % 18
			for i = 2, #rute do
				local a, b = rute[i - 1], rute[i]
				if f <= b[1] then
					local u = (f - a[1]) / (b[1] - a[1])
					local geser = V(0, a[3] + (b[3] - a[3]) * u, a[2] + (b[2] - a[2]) * u)
					setel(geser)
					kabel.Position = K:pos(geser.X, geser.Y + 8, 8 + geser.Z)
					break
				end
			end
		end)
		return 51, 0
	end },
	{ "Jembatan Putar", function(K)
		for i = 0, 2 do K:blok(0, 0, i * 20 + 8, 12, 8, ABU, M.Metal) end
		for i = 0, 1 do
			local z = i * 20 + 18
			local jembatan = K:blok(0, -0.1, z, 4, 12, K:w(i + 1), M.Metal, 1)
			local tombol = K:cakram(4, 0.3, i * 20 + 7, 3, MERAH, M.Neon, 0.3)
			K:papan(tombol, "PUTAR", 4)
			local pusat, putaran, sudut, tunggu = jembatan.Position, 1, PI / 2, 0
			K:anim(function(t, orang, dt)
				for _, o in orang do
					if t > tunggu and K:dalam(o, 4, 0, i * 20 + 7, 2, 2) then putaran, tunggu = putaran + 1, t + 1.5 end
				end
				sudut += math.min(putaran * PI / 2 - sudut, 3 * dt)
				jembatan.CFrame = CFrame.new(pusat) * CFrame.Angles(0, sudut, 0)
				jembatan.CanCollide = math.abs(math.sin(sudut)) < 0.25 -- hanya bisa diinjak saat lurus
			end)
		end
		return 52, 0
	end },
	{ "Kereta Mainan", function(K)
		K:lantai(52, 10, ABU, M.Metal)
		for _, z in { 12, 40 } do K:hias(0, 0.1, z, 44, 0.2, 4, COKLAT, M.WoodPlanks) end
		K:hias(-22, 0.1, 26, 4, 0.2, 32, COKLAT, M.WoodPlanks)
		K:hias(22, 0.1, 26, 4, 0.2, 32, COKLAT, M.WoodPlanks)
		local keliling = 144 -- persegi 44 x 28
		for i = 1, 9 do
			local gerbong = K:bahaya(K:benda(0, 2, 12, 3, 3.5, 3, K:w(i)))
			local jeda = (i - 1) % 3 * 6 + math.floor((i - 1) / 3) * 48
			K:anim(function(t)
				local s = (t * 20 + jeda) % keliling
				local x, z
				if s < 44 then x, z = -22 + s, 12
				elseif s < 72 then x, z = 22, 12 + s - 44
				elseif s < 116 then x, z = 22 - (s - 72), 40
				else x, z = -22, 40 - (s - 116) end
				gerbong.Position = K:pos(x, 2, z)
			end)
		end
		return 52, 0
	end },
	{ "Balok Susun Jatuh", function(K)
		K:blok(0, 0, 6, 10, 6, ABU, M.Metal)
		local tangga = {}
		for i = 1, 5 do
			tangga[i] = K:benda((i % 2 * 2 - 1) * 1.5, i * 3 - 1.5, i * 6 + 8, 6, 3, 6, K:w(i))
		end
		K:blok(0, 15, 47, 10, 8, ABU, M.Metal)
		K:anim(function(t)
			local f = t % 14
			for i, p in tangga do
				local tinggi = math.max(0, 25 - (f - i * 0.6) * 40)
				local muncul = f > i * 0.6 and f < 12.5
				p.CanCollide = muncul and tinggi == 0
				p.Transparency = muncul and (f > 11 and f % 0.3 < 0.15 and 0.6 or 0) or 1
				p.Position = K:pos((i % 2 * 2 - 1) * 1.5, i * 3 - 1.5 + tinggi, i * 6 + 8)
			end
		end)
		return 51, 15
	end },
	{ "Kotak Pegas", function(K)
		K:lantai(12, 10, ABU, M.Metal)
		local y = 0
		for i = 1, 3 do
			local z = i * 14 - 1
			local kotak = K:blok(0, y + 0.2, z, 7, 6, K:w(i), nil, 1.5)
			local kepala = K:bola(0, y - 1, z, 2.5, KUNING)
			local zona = { part = kotak, lompat = 7.2, lebih = 1 }
			table.insert(K.m.zona, zona)
			local dasar = y
			K:anim(function(t)
				local pop = (t + i) % 2.8 < 1.2
				zona.lompat = pop and 17 or 3
				kepala.Position = K:pos(4.5, dasar + (pop and 4 or -1), z)
				kotak.Color = pop and KUNING or K:w(i)
			end)
			y += 10
			K:blok(0, y, z + 8, 9, 7, ABU, M.Metal)
		end
		return 52.5, 30
	end },
	{ "Stempel Raksasa", function(K)
		K:lantai(48, 9, HITAM, M.DiamondPlate).AssemblyLinearVelocity = V(0, 0, -6)
		for i = 1, 4 do
			local z = i * 10 + 2
			local cap = K:bahaya(K:benda(0, 8, z, 9, 4, 4, K:w(i), M.Metal))
			local tuas = K:hias(0, 16, z, 1.5, 10, 1.5, ABU, M.Metal)
			K:anim(function(t)
				local f = (t + i * 0.65) % 2.6
				local y = f < 1.5 and 10 or f < 1.7 and 10 - (f - 1.5) * 40 or f < 2 and 2 or 2 + (f - 2) * 13.3
				cap.Position, tuas.Position = K:pos(0, y, z), K:pos(0, y + 7, z)
			end)
		end
		return 48, 0
	end },
	{ "Gergaji Silang", function(K)
		K:lantai(54, 14, ABU, M.Metal)
		for i = 1, 5 do
			local z = i * 9 + 2
			local alur = K:hias(0, 0.05, z, 14, 0.1, 0.5, HITAM)
			local gergaji = K:bahaya(K:benda(0, 1, z, 0.6, 4, 4, PUTIH, M.Metal))
			gergaji.Shape = Enum.PartType.Cylinder
			local arah = i % 2 == 0 and 0.55 or -0.55
			alur.CFrame = CFrame.new(K:pos(0, 0.05, z)) * CFrame.Angles(0, arah, 0)
			K:anim(function(t)
				local u = math.sin(t * (1.6 + i * 0.12) + i) * 7
				gergaji.CFrame = alur.CFrame * CFrame.new(u, 0.95, 0) * CFrame.Angles(0, PI / 2, 0) * CFrame.Angles(t * 14, 0, 0)
			end)
		end
		return 54, 0
	end },
}

---------------------------------------------------------------- 10. LUAR ANGKASA
TANTANGAN["Luar Angkasa"] = {
	{ "Sabuk Asteroid", function(K)
		for i = 1, 7 do
			local x, y, z = math.sin(i * 2.1) * 4, (i % 3) * 1.5, i * 7.5 - 2
			local batu = K:blok(x, y, z, 5, 5, ABU, M.Slate, 2.5)
			local kerikil = K:bola(x, y - 2.5, z, 4, ABU, M.Slate)
			local asal = batu.Position
			K:anim(function(t)
				batu.CFrame = CFrame.new(asal + V(math.sin(t * 0.7 + i), math.sin(t + i * 2) * 0.8, 0))
					* CFrame.Angles(0, t * 0.4 * (i % 2 * 2 - 1), 0)
				kerikil.CFrame = batu.CFrame * CFrame.new(0, -1.5, 0)
			end)
		end
		return 53, 1.5
	end },
	{ "Orbit Planet", function(K)
		for i = 0, 1 do
			local pz = 15 + i * 21
			K:bola(8, 6, pz, 6, K:w(i + 1), M.Neon)
			for n = 1, 3 do
				local a0 = n * PI * 2 / 3
				local _, setel, asal = K:kendaraan(0, 5 + math.sin(a0) * 5, pz + math.cos(a0) * 8, 6, 5, K:w(n + 2), M.Metal, 1)
				K:anim(function(t)
					local a = a0 + t * 0.55
					setel(K:pos(0, 4.5 + math.sin(a) * 5, pz + math.cos(a) * 8) - asal)
				end)
			end
		end
		K:blok(0, 0, 51, 9, 8, ABU, M.Metal)
		return 55, 0
	end },
	{ "Cincin Warp", function(K)
		for i = 0, 3 do K:blok(0, 0, i * 32 + 10, 12, 12, ABU, M.Metal) end
		for i = 0, 2 do
			local z = i * 32 + 21
			local cincin = K:hias(0, 7, z, 6, 6, 1, K:w(i + 1), M.ForceField)
			K:anim(function(t, orang)
				local x = math.sin(t * 1.2 + i * 2) * 5
				cincin.Position = K:pos(x, 7, z)
				for _, o in orang do
					if (o.pos - cincin.Position).Magnitude < 4.5 then K:pindah(o, 0, 0, i * 32 + 38) end
				end
			end)
		end
		return 112, 0
	end },
	{ "Jembatan Baterai", function(K)
		K:blok(0, 0, 9, 16, 12, ABU, M.Metal)
		local isi = K:cakram(5, 0.3, 9, 4, KUNING, M.Neon, 0.3)
		local teks = K:papan(isi, "", 8)
		local jembatan = K:blok(-3, 0, 41, 4, 52, K:w(1), M.ForceField, 0.6)
		K:blok(0, 0, 73, 10, 8, ABU, M.Metal)
		local daya = 0
		K:anim(function(_, orang, dt)
			local mengisi = false
			for _, o in orang do
				if K:dalam(o, 5, 0, 9, 2.2, 2.2) then mengisi = true end
			end
			daya = math.clamp(daya + (mengisi and 2.2 or -1) * dt, 0, 8)
			teks.Text = "ISI DI SINI: " .. math.ceil(daya) .. " detik"
			K:ada(jembatan, daya > 0, 0.95)
		end)
		return 77, 0
	end },
	{ "Pulsa Gravitasi", function(K)
		for i = 0, 3 do K:blok(0, 0, i * 20 + 7, 8, 8, K:w(i + 1), M.Metal) end
		local inti = K:bola(12, 6, 35, 6, K:w(1), M.Neon)
		local teks = K:papan(inti, "", 12)
		K:anim(function(t, orang)
			local ringan = t % 6 < 3.5
			teks.Text = ringan and "RINGAN - LOMPAT!" or "BERAT - TUNGGU"
			inti.Color = ringan and KUNING or MERAH
			for _, o in orang do
				if K:dalam(o, 0, -8, 37, 9, 36, 30) then K:gaya(o, V(0, G * (ringan and 0.62 or -0.8), 0)) end
			end
		end)
		return 71, 0
	end },
	{ "Ruang Airlock", function(K)
		K:lantai(44, 12, ABU, M.Metal)
		for _, x in { -6.5, 6.5 } do K:benda(x, 6, 25, 1, 12, 24, PUTIH, M.Metal) end
		local masuk = K:benda(0, 6, 13, 12, 12, 1, MERAH, M.Metal)
		local keluar = K:benda(0, 6, 37, 12, 12, 1, MERAH, M.Metal)
		local sinar = K:bahaya(K:benda(0, 1, 25, 12, 0.8, 0.8, K:w(1), M.Neon))
		K:anim(function(t)
			local f = t % 8
			for pintu, buka in { [masuk] = f < 3, [keluar] = f >= 4 and f < 7 } do
				K:ada(pintu, not buka, 0.9)
				pintu.Color = buka and HIJAU or MERAH
			end
			sinar.Position = K:pos(0, 1, 25 + math.sin(t * 1.4) * 9)
		end)
		return 44, 0
	end },
	{ "Roket Pendorong", function(K)
		K:blok(0, 0, 10, 12, 14, ABU, M.Metal)
		local pad = K:cakram(0, 0.3, 10, 4, ORANYE, M.Neon, 0.3)
		K:papan(pad, "AMBIL BAHAN BAKAR, LALU LOMPAT", 14)
		K:blok(0, 0, 63, 14, 14, ABU, M.Metal)
		local batu = {}
		for i = 1, 2 do batu[i] = K:bahaya(K:bola(0, 24 + i * 12, 22 + i * 9, 4, COKLAT, M.Slate)) end
		local bahan = {}
		K:anim(function(t, orang, dt)
			for i, b in batu do b.Position = K:pos(math.sin(t * 1.3 + i * PI) * 10, 24 + i * 12, 22 + i * 9) end
			for _, o in orang do
				if K:dalam(o, 0, 0, 10, 2.5, 2.5) then bahan[o.p] = 4 end
				local _, y, z = K:lokal(o.pos)
				local sisa = bahan[o.p] or 0
				if sisa > 0 and (y > 4.2 or z > 17) and z < 58 then
					K:gaya(o, V(0, G * 0.85, 0))
					bahan[o.p] = sisa - dt
					K:tulis(o, "Bahan bakar " .. math.ceil(sisa))
				end
			end
		end)
		return 70, 0
	end },
	{ "Sorotan UFO", function(K)
		K:lantai(56, 18, HITAM, M.Metal)
		for i = 1, 3 do
			local ufo = K:hias(0, 16, i * 15, 2, 7, 7, ABU, M.Metal)
			ufo.Shape = Enum.PartType.Cylinder
			local sinar = K:hias(0, 0.2, i * 15, 0.3, 7, 7, KUNING, M.Neon)
			sinar.Shape, sinar.Transparency = Enum.PartType.Cylinder, 0.4
			local tegak = CFrame.Angles(0, 0, PI / 2)
			K:anim(function(t, orang)
				local x, z = math.sin(t * 1.1 + i * 2.1) * 6, i * 14 + 2 + math.cos(t * 0.8 + i) * 5
				ufo.CFrame = CFrame.new(K:pos(x, 16, z)) * tegak
				sinar.CFrame = CFrame.new(K:pos(x, 0.2, z)) * tegak
				for _, o in orang do
					local px, _, pz = K:lokal(o.pos)
					if pz > 3 and (px - x) ^ 2 + (pz - z) ^ 2 < 12 then K:pindah(o, 0, 0, 4) end
				end
			end)
		end
		return 56, 0
	end },
	{ "Lubang Hitam", function(K)
		for ix = -3, 3 do
			for iz = -3, 3 do
				if math.abs(ix) <= 1 and math.abs(iz) <= 1 then continue end
				local p = K:blok(ix * 5, 0, iz * 5 + 23, 5, 5, (ix + iz) % 2 == 0 and HITAM or ABU, M.Metal)
				local arah = V(-ix, 0, -iz).Unit
				K:anim(function(t) p.AssemblyLinearVelocity = arah * (6 + math.sin(t * 1.5) * 5) end)
			end
		end
		K:bola(0, -8, 23, 10, Color3.new(0, 0, 0), M.Neon)
		return 40.5, 0
	end },
	{ "Tali Laser Satelit", function(K)
		K:lantai(54, 16, ABU, M.Metal)
		for i = 1, 3 do
			local z = i * 15 + 1
			local a = K:bola(-11, 1.2, z, 2.5, K:w(i), M.Neon)
			local b = K:bola(11, 1.2, z, 2.5, K:w(i), M.Neon)
			local tali = K:bahaya(K:benda(0, 1.2, z, 0.6, 0.6, 22, MERAH, M.Neon))
			K:anim(function(t)
				local pa = K:pos(-11, 1.2, z + math.sin(t * 1.1 + i) * 6)
				local pb = K:pos(11, 1.2, z + math.sin(t * 1.7 + i * 2) * 6)
				a.Position, b.Position = pa, pb
				tali.Size = V(0.6, 0.6, (pb - pa).Magnitude)
				tali.CFrame = CFrame.lookAt((pa + pb) / 2, pb)
			end)
		end
		return 54, 0
	end },
}
end

---------------------------------------------------------------- LOBBY & MODE CROWN
local pindahCheckpoint = pindah
do
---------------------------------------------------------------- PENGATURAN
local HITUNG_ANTRE = 10    -- detik menunggu pemain lain sebelum mulai
local POIN = { Platinum = 5, Gold = 3, Silver = 1 }
local Y = 100

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local MERAH, PUTIH, KUNING = rgb(196, 40, 28), rgb(242, 243, 243), rgb(245, 205, 48)
local BIRU, HIJAU, PINK, UNGU = rgb(13, 105, 172), rgb(75, 151, 75), rgb(255, 102, 204), rgb(140, 80, 180)

local MODES = {
	{ id = "Platinum", butuh = 16, lolos = { 12, 8, 4, 1 }, warna = rgb(200, 230, 240), x = 800 },
	{ id = "Gold",     butuh = 8,  lolos = { 5, 3, 1 },     warna = KUNING,             x = 1600 },
	{ id = "Silver",   butuh = 4,  lolos = { 2, 1 },        warna = rgb(165, 170, 180), x = 2400 },
}

---------------------------------------------------------------- ALAT BANTU
local function part(induk, size, pos, warna, material)
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.Position, p.Color = true, size, pos, warna
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = induk
	return p
end

local function label(parent, size, pos, teks)
	local t = Instance.new("TextLabel")
	t.Size, t.Position, t.Text = size, pos or UDim2.new(), teks or ""
	t.BackgroundTransparency, t.TextScaled = 1, true
	t.Font, t.TextColor3, t.TextStrokeTransparency = Enum.Font.FredokaOne, PUTIH, 0
	t.Parent = parent
	return t
end

local function papan(p, teks)
	local g = Instance.new("BillboardGui")
	g.Size, g.StudsOffset, g.MaxDistance = UDim2.fromScale(12, 4), Vector3.new(0, 5, 0), 200
	g.Parent = p
	return label(g, UDim2.fromScale(1, 1), nil, teks)
end

local gui = {}  -- [player] = { info, besar }
local function tulis(daftar, kunci, teks)
	for _, p in daftar do
		if gui[p] then gui[p][kunci].Text = teks end
	end
end

local function pindah(player, pos)
	local char = player.Character
	if not char or not char:FindFirstChild("HumanoidRootPart") then return end
	pcall(function() player:RequestStreamAroundAsync(pos) end)
	char.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(CFrame.lookAlong(pos, Vector3.zAxis))
end

---------------------------------------------------------------- DATA CROWN
local okStore, simpan, ranking = pcall(function()
	return DataStoreService:GetDataStore("CrownData_v1"), DataStoreService:GetOrderedDataStore("CrownPoin_v1")
end)
if not okStore then warn("DataStore tidak aktif, crown tidak tersimpan") simpan, ranking = nil, nil end

local segarkanPapan  -- diisi di bagian lobby

local function hitungPoin(d)
	local jumlah = 0
	for mode, nilai in POIN do jumlah += (d[mode] or 0) * nilai end
	return jumlah
end

local cacheCrown = {}  -- [userId] = data crown

local function tampilkanCrown(player, d)
	cacheCrown[player.UserId] = d
	local stats = player:FindFirstChild("leaderstats")
	if stats then stats.Poin.Value = hitungPoin(d) end
	pcall(function() ranking:SetAsync(tostring(player.UserId), hitungPoin(d)) end)
end

local function tambahCrown(player, mode)
	if not simpan then
		local stats = player:FindFirstChild("leaderstats")
		if stats then stats.Poin.Value += POIN[mode] end
		return
	end
	local ok, data = pcall(function()
		return simpan:UpdateAsync(tostring(player.UserId), function(d)
			d = d or {}
			d[mode] = (d[mode] or 0) + 1
			return d
		end)
	end)
	if ok and data then
		tampilkanCrown(player, data)
		task.spawn(segarkanPapan)
	else
		warn("Gagal menyimpan crown " .. player.Name)
	end
end

---------------------------------------------------------------- MAP CROWN (tiap map punya 10 tantangan sendiri)
local TANTANGAN_PER_STAGE = 10

local MERAHM, BIRUM, KUNINGM, HIJAUM = rgb(196, 40, 28), rgb(13, 105, 172), rgb(245, 205, 48), rgb(75, 151, 75)
local ORANYEM, UNGUM, PINKM, TOSKA = rgb(218, 133, 65), rgb(140, 80, 180), rgb(255, 102, 204), rgb(18, 190, 200)
local LIME, PUTIHM, HITAM, MUDA = rgb(160, 220, 60), rgb(242, 243, 243), rgb(40, 40, 45), rgb(150, 210, 255)

local MAPS = {  -- nama, { pad = warna checkpoint, warna = warna balok }
	{ "Permen Pelangi", { jenis = "candy", pad = PUTIHM, warna = { MERAHM, ORANYEM, KUNINGM, HIJAUM, BIRUM, UNGUM } } },
	{ "Lautan Biru",    { jenis = "laut", pad = BIRUM,  warna = { TOSKA, MUDA, PUTIHM, BIRUM } } },
	{ "Gunung Api",     { jenis = "api", pad = HITAM,  warna = { MERAHM, ORANYEM, KUNINGM } } },
	{ "Hutan Rimba",    { jenis = "hutan", pad = rgb(105, 70, 40), warna = { HIJAUM, LIME, rgb(160, 110, 60) } } },
	{ "Negeri Gulali",  { jenis = "candy", pad = UNGUM,  warna = { PINKM, MUDA, PUTIHM, rgb(200, 170, 255) } } },
	{ "Neon Malam",     { jenis = "neon", pad = HITAM,  warna = { TOSKA, PINKM, LIME, KUNINGM } } },
	{ "Gurun Emas",     { jenis = "gurun", pad = ORANYEM, warna = { KUNINGM, rgb(215, 197, 154), ORANYEM } } },
	{ "Salju Kristal",  { jenis = "salju", pad = MUDA,   warna = { PUTIHM, rgb(180, 240, 255), MUDA } } },
	{ "Pabrik Mainan",  { jenis = "pabrik", pad = MERAHM, warna = { MERAHM, BIRUM, KUNINGM, HIJAUM } } },
	{ "Luar Angkasa",   { jenis = "angkasa", pad = PINKM,  warna = { UNGUM, HITAM, BIRUM, PUTIHM } } },
}

for _, info in MAPS do
	assert(TANTANGAN[info[1]] and #TANTANGAN[info[1]] == TANTANGAN_PER_STAGE, "Tantangan map tidak lengkap: " .. info[1])
end

---------------------------------------------------------------- HIASAN TEMA (dipakai di arena dan gambar spin)
local LANTAI = { laut = rgb(22, 104, 184), api = rgb(255, 90, 20), hutan = rgb(60, 140, 60),
	salju = rgb(232, 244, 255), gurun = rgb(232, 200, 120), pabrik = rgb(108, 112, 124) }

local function kotak(induk, pos, ukuran, warna, stud, neon)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.Position, p.Color = ukuran, pos, warna
	p.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.Parent = induk
	if stud then
		local nx, nz = math.max(1, math.floor(ukuran.X / 3)), math.max(1, math.floor(ukuran.Z / 3))
		for i = 1, nx do
			for k = 1, nz do
				local s = p:Clone()
				s:ClearAllChildren()
				s.Shape = Enum.PartType.Cylinder
				s.Size = Vector3.new(0.5, 1.4, 1.4)
				s.CFrame = CFrame.new(pos + Vector3.new((i - 0.5) * ukuran.X / nx - ukuran.X / 2, ukuran.Y / 2 + 0.25,
					(k - 0.5) * ukuran.Z / nz - ukuran.Z / 2)) * CFrame.Angles(0, 0, math.pi / 2)
				s.Parent = p
			end
		end
	end
	return p
end

local function tabung(induk, pos, diameter, tinggi, warna)
	local p = kotak(induk, pos, Vector3.new(tinggi, diameter, diameter), warna)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
end

-- o = titik tengah permukaan pulau hiasan
local function hiasan(induk, tema, o, acakH)
	local jenis, pal = tema.jenis, tema.warna
	local function warnaAcak() return pal[acakH:NextInteger(1, #pal)] end
	local function k(x, y, z, sx, sy, sz, warna, stud, neon)
		return kotak(induk, o + Vector3.new(x, y + sy / 2, z), Vector3.new(sx, sy, sz), warna, stud, neon)
	end
	if jenis == "angkasa" then
		for _ = 1, 4 do
			k(acakH:NextNumber(-7, 7), acakH:NextNumber(-6, 14), acakH:NextNumber(-7, 7), 6, 2, 3, warnaAcak(), true)
		end
		for i, lebar in { 5, 8, 9, 8, 5 } do k(0, 16 + i * 1.5, 0, lebar, 1.5, lebar, rgb(218, 133, 65), i == 5) end
		return
	end
	k(0, -2, 0, 14, 2, 14, LANTAI[jenis] or tema.pad, true)
	if jenis == "hutan" or jenis == "salju" then
		for _, t in { { -3, -3 }, { 4, 0 }, { -2, 4 } } do
			k(t[1], 0, t[2], 1.5, 4, 1.5, rgb(105, 70, 40))
			local daun = jenis == "salju" and (t[1] > 0 and rgb(47, 125, 98) or rgb(242, 243, 243))
				or (t[1] > 0 and rgb(160, 220, 60) or rgb(47, 125, 50))
			for i, lebar in { 7, 5.5, 4, 2 } do k(t[1], 2.5 + i * 1.5, t[2], lebar, 1.5, lebar, daun, i == 4) end
		end
	elseif jenis == "gurun" then
		for i, lebar in { 9, 7, 5, 3, 1.5 } do k(2, (i - 1) * 1.5, 2, lebar, 1.5, lebar, rgb(245, 205, 48), i == 5) end
		local hijau = rgb(75, 151, 75)
		k(-4, 0, -3, 1.6, 9, 1.6, hijau, true)
		k(-2.5, 3, -3, 1.6, 1.4, 1.6, hijau)
		k(-1.2, 3, -3, 1.4, 4, 1.6, hijau, true)
	elseif jenis == "api" then
		for i, lebar in { 12, 9, 7, 5 } do k(0, (i - 1) * 2.5, 0, lebar, 2.5, lebar, rgb(74, 58, 56), true) end
		k(0, 10, 0, 3, 1.5, 3, rgb(255, 176, 32), false, true)
		k(0, 13, 0, 1.5, 1.5, 1.5, rgb(255, 120, 20), false, true)
	elseif jenis == "laut" then
		k(0, 0, 0, 7, 2, 11, rgb(160, 110, 60), true)
		k(0, 2, 0, 1, 9, 1, rgb(105, 70, 40))
		k(0, 5, 2.2, 0.5, 5, 3.5, acakH:NextInteger(1, 2) == 1 and rgb(242, 243, 243) or rgb(196, 40, 28))
	elseif jenis == "pabrik" then
		for _, t in { { -3, -2 }, { 3, 1 }, { -2, 4 } } do
			local tinggi = acakH:NextInteger(4, 11)
			k(t[1], 0, t[2], 3.5, tinggi, 3.5, warnaAcak(), true)
			tabung(induk, o + Vector3.new(t[1], tinggi + 2, t[2]), 2.4, 3, rgb(80, 84, 92))
		end
	elseif jenis == "candy" then
		for _, t in { { -4, -2 }, { 3, 2 }, { -1, 5 } } do
			local tinggi = acakH:NextInteger(5, 11)
			tabung(induk, o + Vector3.new(t[1], tinggi / 2, t[2]), 1, tinggi, rgb(242, 243, 243))
			for i, lebar in { 4, 6, 4 } do k(t[1], tinggi + (i - 1) * 1.5, t[2], lebar, 1.5, 2.5, warnaAcak(), i == 3) end
		end
	elseif jenis == "neon" then
		for _, t in { { -3, -2 }, { 3, 2 }, { -2, 4 } } do
			local tinggi = acakH:NextInteger(8, 18)
			k(t[1], 0, t[2], 4, tinggi, 4, rgb(34, 34, 58), true)
			for y = 2, tinggi - 2, 4 do k(t[1], y, t[2], 4.2, 1, 4.2, warnaAcak(), false, true) end
		end
	end
end

local function lantaiTema(induk, tema, pusatX, y, zAwal, zAkhir, lebar)
	local warna = LANTAI[tema.jenis]
	if not warna then return end
	local i = 0
	for z = zAwal, zAkhir, 100 do
		i += 1
		kotak(induk, Vector3.new(pusatX, y + (i % 2) * 0.3, z + 50), Vector3.new(lebar, 2, 100), warna, false, tema.jenis == "api")
	end
end

-- gambar 3D mini untuk layar spin
local function gambarMap(induk, tema)
	local vp = Instance.new("ViewportFrame")
	vp.Size, vp.Position = UDim2.fromScale(0.96, 0.6), UDim2.fromScale(0.02, 0.02)
	vp.BackgroundColor3 = (tema.jenis == "neon" or tema.jenis == "angkasa") and rgb(20, 16, 56)
		or tema.jenis == "api" and rgb(120, 40, 30) or rgb(143, 208, 255)
	vp.Ambient, vp.LightColor, vp.LightDirection = rgb(150, 150, 160), rgb(255, 245, 225), Vector3.new(1, -2, -1)
	vp.Visible = false
	local isi = Instance.new("Model")
	isi.Parent = vp
	lantaiTema(isi, tema, 0, -10, -100, 0, 160)
	kotak(isi, Vector3.new(0, -1, 14), Vector3.new(14, 2, 8), tema.pad, true)
	for i = 1, 5 do
		kotak(isi, Vector3.new((i % 2 * 2 - 1) * 4, i * 0.8 - 1, 14 - i * 8), Vector3.new(6, 2, 5), tema.warna[(i - 1) % #tema.warna + 1], true)
	end
	kotak(isi, Vector3.new(0, 4, -36), Vector3.new(14, 2, 7), tema.pad, true)
	for _, x in { -6, 6 } do kotak(isi, Vector3.new(x, 10, -36), Vector3.new(1.5, 10, 1.5), rgb(245, 205, 48)) end
	local acakH = Random.new(5)
	for _, t in { { -20, -2 }, { 20, -8 }, { -22, -28 }, { 22, -34 } } do
		hiasan(isi, tema, Vector3.new(t[1], -2, t[2]), acakH)
	end
	local kamera = Instance.new("Camera")
	kamera.FieldOfView = 50
	kamera.CFrame = CFrame.lookAt(Vector3.new(16, 27, 38), Vector3.new(0, 0, -14))
	kamera.Parent = vp
	vp.CurrentCamera = kamera
	vp.Parent = induk
	return vp
end

local layarSpin = {}  -- [player] = { bingkai, gambar, kartu }

local function buatLayarSpin(player, screen)
	local bingkai = Instance.new("Frame")
	bingkai.AnchorPoint, bingkai.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	bingkai.Size, bingkai.BackgroundColor3, bingkai.Visible = UDim2.fromScale(0.7, 0.72), rgb(28, 30, 55), false
	local rasio = Instance.new("UIAspectRatioConstraint")
	rasio.AspectRatio, rasio.Parent = 1.35, bingkai
	local gambar, kartu = {}, {}
	for i, map in MAPS do
		gambar[i] = gambarMap(bingkai, map[2])
		local t = label(bingkai, UDim2.fromScale(0.184, 0.14), UDim2.fromScale(0.02 + (i - 1) % 5 * 0.194, 0.67 + (i - 1) // 5 * 0.16), map[1])
		t.BackgroundTransparency, t.BackgroundColor3, t.TextWrapped = 0, map[2].warna[1], true
		local garis = Instance.new("UIStroke")
		garis.ApplyStrokeMode, garis.Color, garis.Thickness, garis.Enabled = Enum.ApplyStrokeMode.Border, rgb(255, 255, 255), 5, false
		garis.Parent = t
		kartu[i] = garis
	end
	bingkai.Parent = screen
	layarSpin[player] = { bingkai = bingkai, gambar = gambar, kartu = kartu }
end

local function sorotMap(daftar, pilih)
	for _, p in daftar do
		local l = layarSpin[p]
		if not l then continue end
		l.bingkai.Visible = pilih ~= nil
		for i in MAPS do
			l.gambar[i].Visible, l.kartu[i].Enabled = i == pilih, i == pilih
		end
	end
end

local function bangunMap(mode, namaMap)
	local tema
	for _, info in MAPS do
		if info[1] == namaMap then tema = info[2] end
	end
	local m = { folder = Instance.new("Folder"), x = mode.x, animasi = {}, bahaya = {}, zona = {}, cek = {} }
	m.folder.Name = "Arena" .. mode.id
	m.folder.Parent = workspace

	-- checkpoint memakai balok stud; brick() menulis ke "map", jadi dipinjam sebentar (tanpa yield)
	local function padStud(pos, size, color)
		local lama = map
		map = m.folder
		local p = brick(pos, size, color)
		map = lama
		return p
	end

	local ok, err = pcall(function()
		local X = mode.x
		m.awal = padStud(Vector3.new(X, Y - 1, -15), Vector3.new(36, 2, 30), mode.warna)
		m.gerbang = CrownMesin.baru(m, tema.warna, X, Y, 0):benda(0, 12, 0, 36, 24, 1, PUTIHM, Enum.Material.ForceField)
		m.cek[0] = { pos = Vector3.new(X, Y, -8), setengah = 18, pad = m.awal }
		local daftar = CrownMesin.susun(TANTANGAN[namaMap], Random.new())
		local y, z = Y, 0
		for n, t in daftar do
			local K = CrownMesin.baru(m, tema.warna, X, y, z)
			local panjang, selisih = t[2](K)
			y += selisih
			z += panjang + 3
			local lebar = n == TANTANGAN_PER_STAGE and 18 or 12
			local pad = padStud(Vector3.new(X, y - 1, z + lebar / 2), Vector3.new(lebar, 2, lebar), tema.pad)
			m.cek[n] = { pos = Vector3.new(X, y, z + lebar / 2), setengah = lebar / 2 + 1, pad = pad }
			m.cek[n - 1].nama = t[1]
			K:papan(pad, n == TANTANGAN_PER_STAGE and "🏆 SYARAT MAP SELESAI 🏆" or (n .. " / " .. TANTANGAN_PER_STAGE))
			z += lebar
		end

		-- arena bertahan: palang berputar + benda jatuh bertanda
		local pusat = Vector3.new(X, y, z + 60)
		local K = CrownMesin.baru(m, tema.warna, X, y, pusat.Z)
		K:cakram(0, 0, 0, 40, tema.pad)
		K:papan(K:hias(0, 8, 0, 1, 1, 1, PUTIHM), "BERTAHAN " .. LAMA_BERTAHAN .. " DETIK!", 16)
		local palang = K:bahaya(K:benda(0, 1, 0, 40, 1, 1.4, MERAHM, Enum.Material.Neon))
		K:anim(function(t)
			palang.CFrame = CFrame.new(K:pos(0, 1, 0)) * CFrame.Angles(0, t * 1.1, 0)
		end)
		local rng = Random.new()
		for i = 1, 4 do
			local tanda = K:hias(0, 0.15, 0, 5, 0.2, 5, KUNINGM, Enum.Material.Neon)
			local jatuh = K:bahaya(K:bola(0, 30, 0, 4, K:w(i), Enum.Material.Neon))
			local siklus, x, dz = -1, 0, 0
			K:anim(function(t)
				local u = t / 3 + i / 4
				if math.floor(u) ~= siklus then
					siklus, x, dz = math.floor(u), rng:NextNumber(-13, 13), rng:NextNumber(-13, 13)
					tanda.Position = K:pos(x, 0.15, dz)
				end
				local f = u % 1
				tanda.Transparency = f < 0.75 and 0.3 or 1
				K:aktif(jatuh, f > 0.4 and f < 0.8)
				jatuh.Position = K:pos(x, math.max(1.5, 30 - math.max(0, f - 0.4) * 90), dz)
			end)
		end
		m.pusatBertahan = pusat
		m.panjang = pusat.Z + 30
	end)
	if not ok then m.folder:Destroy() error(err) end

	local acakH = Random.new()
	for n, c in m.cek do
		if n > 0 then
			hiasan(m.folder, tema, Vector3.new(m.x + (n % 2 * 2 - 1) * 42, c.pos.Y - 6, c.pos.Z), acakH)
		end
	end
	lantaiTema(m.folder, tema, m.x, Y - 45, -100, m.panjang, 220)
	return m
end

---------------------------------------------------------------- LOBBY
local lobby = Instance.new("Folder")
lobby.Name, lobby.Parent = "Lobby", workspace
part(lobby, Vector3.new(140, 2, 120), Vector3.new(0, Y - 1, 0), rgb(90, 170, 220))
for _, s in { { 140, 2, 0, 61 }, { 140, 2, 0, -61 }, { 2, 120, 71, 0 }, { 2, 120, -71, 0 } } do
	part(lobby, Vector3.new(s[1], 8, s[2]), Vector3.new(s[3], Y + 4, s[4]), PUTIH).Transparency = 0.6
end

local spawnPad = Instance.new("SpawnLocation")
spawnPad.Anchored, spawnPad.Size, spawnPad.Position = true, Vector3.new(14, 1, 14), Vector3.new(0, Y + 0.5, -30)
spawnPad.Color, spawnPad.Duration, spawnPad.Parent = HIJAU, 0, lobby

local function posLobby() return Vector3.new(math.random(-8, 8), Y + 5, -30 + math.random(-5, 5)) end

-- papan top 10
local PUSAT = Vector3.new(-44, Y + 16.5, 45)
local WARNA_PAPAN = {
	emas = rgb(245, 190, 40),
	gelap = rgb(28, 30, 55),
	platina = rgb(205, 235, 245),
	perak = rgb(165, 170, 180),
	merah = rgb(190, 40, 60),
}
local BENTUK = {  -- bentuk, ukuran xyz, posisi xyz, warna, putar
	{ "box", 30, 22, 1, 0, 0, 0, "gelap", 0 },
	{ "box", 32, 1.4, 1.8, 0, 11.5, 0, "emas", 0 },
	{ "box", 32, 1.4, 1.8, 0, -11.5, 0, "emas", 0 },
	{ "box", 1.4, 22, 1.8, -15.5, 0, 0, "emas", 0 },
	{ "cyl", 2.4, 28, 2.4, -17.67, 0, 0, "emas", 0 },
	{ "ball", 3.4, 3.4, 3.4, -17.67, 15.2, 0, "merah", 0 },
	{ "cyl", 4, 1.5, 4, -17.67, -13.2, 0, "gelap", 0 },
	{ "box", 1.4, 22, 1.8, 15.5, 0, 0, "emas", 0 },
	{ "cyl", 2.4, 28, 2.4, 17.67, 0, 0, "emas", 0 },
	{ "ball", 3.4, 3.4, 3.4, 17.67, 15.2, 0, "merah", 0 },
	{ "cyl", 4, 1.5, 4, 17.67, -13.2, 0, "gelap", 0 },
	{ "box", 40, 1.5, 6, 0, -14.7, 0, "gelap", 0 },
	{ "box", 36, 1, 5, 0, -13.5, 0, "emas", 0 },
	{ "box", 7.8, 1.82, 1.6, 0, 14.6, 0, "platina", 0 },
	{ "box", 1.95, 1.95, 1.2, -2.86, 16.03, 0, "platina", 45 },
	{ "ball", 1.3, 1.3, 1.3, -2.86, 17.98, 0, "platina", 0 },
	{ "box", 0.65, 1.95, 0.8, -2.86, 17.005, 0, "platina", 0 },
	{ "box", 1.95, 1.95, 1.2, 0, 16.03, 0, "platina", 45 },
	{ "ball", 1.3, 1.3, 1.3, 0, 19.28, 0, "merah", 0 },
	{ "box", 0.65, 3.25, 0.8, 0, 17.655, 0, "platina", 0 },
	{ "box", 1.95, 1.95, 1.2, 2.86, 16.03, 0, "platina", 45 },
	{ "ball", 1.3, 1.3, 1.3, 2.86, 17.98, 0, "platina", 0 },
	{ "box", 0.65, 1.95, 0.8, 2.86, 17.005, 0, "platina", 0 },
	{ "box", 6, 1.4, 1.6, -10, 13.8, 0, "emas", 0 },
	{ "box", 1.5, 1.5, 1.2, -12.2, 14.9, 0, "emas", 45 },
	{ "ball", 1, 1, 1, -12.2, 16.4, 0, "emas", 0 },
	{ "box", 0.5, 1.5, 0.8, -12.2, 15.65, 0, "emas", 0 },
	{ "box", 1.5, 1.5, 1.2, -10, 14.9, 0, "emas", 45 },
	{ "ball", 1, 1, 1, -10, 17.4, 0, "merah", 0 },
	{ "box", 0.5, 2.5, 0.8, -10, 16.15, 0, "emas", 0 },
	{ "box", 1.5, 1.5, 1.2, -7.8, 14.9, 0, "emas", 45 },
	{ "ball", 1, 1, 1, -7.8, 16.4, 0, "emas", 0 },
	{ "box", 0.5, 1.5, 0.8, -7.8, 15.65, 0, "emas", 0 },
	{ "box", 6, 1.4, 1.6, 10, 13.8, 0, "perak", 0 },
	{ "box", 1.5, 1.5, 1.2, 7.8, 14.9, 0, "perak", 45 },
	{ "ball", 1, 1, 1, 7.8, 16.4, 0, "perak", 0 },
	{ "box", 0.5, 1.5, 0.8, 7.8, 15.65, 0, "perak", 0 },
	{ "box", 1.5, 1.5, 1.2, 10, 14.9, 0, "perak", 45 },
	{ "ball", 1, 1, 1, 10, 17.4, 0, "merah", 0 },
	{ "box", 0.5, 2.5, 0.8, 10, 16.15, 0, "perak", 0 },
	{ "box", 1.5, 1.5, 1.2, 12.2, 14.9, 0, "perak", 45 },
	{ "ball", 1, 1, 1, 12.2, 16.4, 0, "perak", 0 },
	{ "box", 0.5, 1.5, 0.8, 12.2, 15.65, 0, "perak", 0 },
}
local board
for i, b in BENTUK do
	local bentuk, sx, sy, sz, px, py, pz, warna, putar = table.unpack(b)
	local pos = PUSAT + Vector3.new(px, py, pz)
	local material = warna == "gelap" and Enum.Material.SmoothPlastic or Enum.Material.Metal
	local p = part(lobby, Vector3.new(sx, sy, sz), pos, WARNA_PAPAN[warna], material)
	if bentuk == "cyl" then
		p.Shape, p.Size = Enum.PartType.Cylinder, Vector3.new(sy, sx, sz)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	elseif bentuk == "ball" then
		p.Shape = Enum.PartType.Ball
	elseif putar ~= 0 then
		p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(putar))
	end
	if i == 1 then board = p end
end

local sg = Instance.new("SurfaceGui")
sg.Face, sg.SizingMode, sg.PixelsPerStud, sg.Parent = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 30, board
label(sg, UDim2.fromScale(1, 0.11), nil, "👑 TOP 10 CROWN 👑").TextColor3 = KUNING

local function barisPapan(y, isi)
	local kolom, x = {}, 0.02
	for i, lebar in { 0.08, 0.4, 0.12, 0.12, 0.12, 0.12 } do
		kolom[i] = label(sg, UDim2.fromScale(lebar, 0.065), UDim2.fromScale(x, y), isi[i])
		x += lebar
	end
	return kolom
end

barisPapan(0.13, { "#", "NAMA", "PLAT", "GOLD", "SILVER", "POIN" })
local baris = {}
for i = 1, 10 do
	baris[i] = barisPapan(0.13 + i * 0.075, { tostring(i), "-", "", "", "", "" })
end
label(sg, UDim2.fromScale(1, 0.05), UDim2.fromScale(0, 0.945), "Platinum = 5  |  Gold = 3  |  Silver = 1")

-- PODIUM 3 JUARA (balok stud)
local PODIUM = {
	{ x = -12, tinggi = 6, warna = rgb(245, 205, 48) },   -- juara 1
	{ x = -6,  tinggi = 4, warna = rgb(190, 200, 210) },  -- juara 2
	{ x = -18, tinggi = 3, warna = rgb(205, 127, 50) },   -- juara 3
}
brick(Vector3.new(-12, Y + 0.25, 45), Vector3.new(20, 0.5, 8), rgb(196, 40, 28))
for i, s in PODIUM do
	local balok = brick(Vector3.new(s.x, Y + s.tinggi / 2, 45), Vector3.new(6, s.tinggi, 6), s.warna)
	local muka = Instance.new("SurfaceGui")
	muka.Face, muka.Parent = Enum.NormalId.Front, balok
	label(muka, UDim2.fromScale(1, 1), nil, tostring(i))
	local jangkar = part(lobby, Vector3.one, Vector3.new(s.x, Y + s.tinggi + 7, 45), s.warna)
	jangkar.Transparency, jangkar.CanCollide = 1, false
	s.nama = papan(jangkar, "-")
	s.nama.Parent.Size, s.nama.Parent.StudsOffset = UDim2.fromScale(6, 1.6), Vector3.new(0, (i - 1) % 2, 0)
end

local function buatPatung(i, userId)
	local s = PODIUM[i]
	if userId == s.id then return end
	local ok, model = pcall(Players.CreateHumanoidModelFromUserId, Players, userId)
	if not ok or not model then return end
	if s.patung then s.patung:Destroy() end
	s.patung, s.id = model, userId
	model.Name = "Juara" .. i
	model.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model.HumanoidRootPart.Anchored = true
	local tinggi = model.Humanoid.HipHeight + model.HumanoidRootPart.Size.Y / 2
	model:PivotTo(CFrame.lookAlong(Vector3.new(s.x, Y + s.tinggi + 0.4 + tinggi, 45), -Vector3.zAxis))
	model.Parent = lobby
end

local hiasanAktif, pasangAura  -- diisi setelah Toko dibuat
local function hiasNama(label_, nama, aktif)
	local garis = label_:FindFirstChildOfClass("UIStroke")
	if aktif and not garis then
		garis = Instance.new("UIStroke")
		garis.Color, garis.Thickness, garis.Parent = PINK, 3, label_
	elseif not aktif and garis then
		garis:Destroy()
	end
	label_.TextColor3 = aktif and KUNING or PUTIH
	label_.Text = aktif and ("✨ " .. nama .. " ✨") or nama
end

local sedangSegar = false
function segarkanPapan()
	if not ranking or sedangSegar then return end
	sedangSegar = true
	local ok, isi = pcall(function() return ranking:GetSortedAsync(false, 10):GetCurrentPage() end)
	if ok then
		for i = 1, 10 do
			local d = isi[i]
			if d then
				local okNama, nama = pcall(Players.GetNameFromUserIdAsync, Players, tonumber(d.key))
				nama = okNama and nama or "Pemain"
				local id = tonumber(d.key)
				if not cacheCrown[id] then
					local okData, data = pcall(function() return simpan:GetAsync(d.key) end)
					cacheCrown[id] = okData and data or nil
				end
				local c = cacheCrown[id] or {}
				for k, v in { nama, c.Platinum or 0, c.Gold or 0, c.Silver or 0, d.value } do
					baris[i][k + 1].Text = tostring(v)
				end
				hiasNama(baris[i][2], nama, hiasanAktif and hiasanAktif(id))
				if i <= 3 then
					PODIUM[i].nama.Text = nama .. " (" .. d.value .. " poin)"
					buatPatung(i, tonumber(d.key))
					if pasangAura then pasangAura(i, hiasanAktif(id)) end
				end
			else
				for k = 2, 6 do baris[i][k].Text = k == 2 and "-" or "" end
				hiasNama(baris[i][2], "-", false)
			end
		end
	end
	sedangSegar = false
end

---------------------------------------------------------------- PERTANDINGAN
local antre, papanMode, jalan, ikut = {}, {}, {}, {}  -- ikut[player] = data peserta
local pasangAuraPodium  -- diisi di bagian efek aura
local function gerakNormalPemain(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.UseJumpPower = false
		hum.JumpHeight, hum.WalkSpeed = LOMPAT_NORMAL, LARI_NORMAL
	end
end


local function updateAntrean(mode, sisa)
	papanMode[mode].Text = mode.id:upper() .. " CROWN\n"
		.. (jalan[mode] and "Sedang bertanding" or (#antre[mode] .. " / " .. mode.butuh .. " pemain"))
		.. (sisa and ("\nMulai dalam " .. sisa) or "")
end

local function keluarAntre(player)
	for _, mode in MODES do
		local i = table.find(antre[mode], player)
		if i then
			table.remove(antre[mode], i)
			updateAntrean(mode)
			return mode
		end
	end
end

local menyerah = {}

local function aktif(daftar)
	local hasil = {}
	for _, p in daftar do
		if p.Parent == Players and not menyerah[p] then table.insert(hasil, p) end
	end
	return hasil
end

---------------------------------------------------------------- TOKO ROBUX (semua keputusan di server)
-- Tidak ada RemoteEvent: tombol memakai ProximityPrompt yang dibuat server.
-- Developer Product menjadi "tiket" tersimpan; tiket baru dipotong setelah efeknya bisa diberikan.
local Toko = (function()
	local T = {}
	local store
	do
		local ok, hasil = pcall(function() return DataStoreService:GetDataStore("TokoCrown_v1") end)
		if ok then
			store = hasil
			if RunService:IsStudio() and not pcall(function() store:GetAsync("tes") end) then
				store = nil
				warn("Toko: API DataStore mati di Studio, tiket hanya disimpan sementara")
			end
		end
	end
	local cache, niat, kunci, aura, hud = {}, {}, {}, {}, {}

	local function kosong() return { skip = 0, skipMap = 0, pilih = 0, resi = {} } end
	local function teksHarga(jenis) return PRODUK[jenis].nama .. " - " .. PRODUK[jenis].harga .. " Robux" end
	T.teksHarga = teksHarga

	-- ubah data secara atomik. f(d) mengembalikan false untuk membatalkan.
	local function ubah(userId, f)
		if not store then
			if not RunService:IsStudio() then return false end
			local d = cache[userId] or kosong()
			if f(d) == false then return true, nil end
			cache[userId] = d
			return true, d
		end
		local ok, d = pcall(function()
			return store:UpdateAsync(tostring(userId), function(lama)
				local baru = lama or kosong()
				if f(baru) == false then return nil end
				return baru
			end)
		end)
		if ok and d then cache[userId] = d end
		return ok, d
	end

	function T.perbaruiHud(player)
		local l = hud[player]
		if not l then return end
		local d = cache[player.UserId] or kosong()
		l.Text = "Skip Tantangan 5 R$ (" .. d.skip .. ") | Skip Map 50 R$ (" .. d.skipMap .. ") | Pilih Map 20 R$ (" .. d.pilih
			.. ") | Aura + Emote 200 R$" .. (aura[player.UserId] and " ✅" or "")
	end

	function T.muat(player, label)
		hud[player] = label
		T.perbaruiHud(player)
		if store then
			local ok, d = pcall(function() return store:GetAsync(tostring(player.UserId)) end)
			if ok and d then cache[player.UserId] = d end
		end
		T.punyaAura(player.UserId)
		T.perbaruiHud(player)
	end

	function T.keluar(player)
		hud[player], niat[player], kunci[player] = nil, nil, nil
		cache[player.UserId] = nil
	end

	-- apakah efek boleh diberikan SEKARANG? mengembalikan fungsi penerap, atau nil + alasan
	local function siapPakai(player, jenis)
		local d = ikut[player]
		if not d or not d.stage or not d.stage.jalan or d.finish then return nil, "Hanya bisa dipakai saat bermain map Crown" end
		if d.bertahan then return nil, "Tidak bisa dipakai saat fase bertahan" end
		if jenis == "skip" then
			if d.nomor >= TANTANGAN_PER_STAGE - 1 then return nil, "Tantangan terakhir tidak bisa di-skip" end
			if d.skip >= MAKS_SKIP_PER_MAP then return nil, "Maksimal " .. MAKS_SKIP_PER_MAP .. " skip per map" end
			return function()
				d.skip += 1
				d.nomor += 1
				d.cek = d.stage.m.cek[d.nomor].pos + Vector3.new(0, 4, 0)
				task.spawn(pindah, player, d.cek)
				beritahu(player, "Tantangan dilewati!")
			end
		end
		if d.stage.final then return nil, "Skip Map tidak tersedia di stage final (juara harus bermain)" end
		if #d.stage.selesai >= d.stage.kuota then return nil, "Kuota lolos sudah penuh" end
		return function() d.stage.lewati(player) end
	end

	local function tawarkan(player, jenis)
		local id = PRODUK[jenis].id
		if id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, id)
		elseif RunService:IsStudio() then
			ubah(player.UserId, function(d) d[jenis] += 1 end)
			beritahu(player, "Mode tes Studio: 1 tiket " .. PRODUK[jenis].nama .. " (tekan sekali lagi)")
			T.perbaruiHud(player)
		else
			beritahu(player, PRODUK[jenis].nama .. " belum dijual (ID produk belum diisi)")
		end
	end

	-- jenis = "skip" | "skipMap"
	function T.gunakan(player, jenis)
		if kunci[player] then return end
		kunci[player] = true
		local terapkan, alasan = siapPakai(player, jenis)
		if not terapkan then
			beritahu(player, alasan)
		elseif (cache[player.UserId] or kosong())[jenis] < 1 then
			local d = ikut[player]
			niat[player] = { jenis = jenis, d = d, nomor = d.nomor }
			tawarkan(player, jenis)
		else
			local ok, hasil = ubah(player.UserId, function(d)
				if d[jenis] < 1 then return false end
				d[jenis] -= 1
			end)
			if ok and hasil then
				-- keadaan bisa berubah selama menyimpan: periksa lagi, kembalikan tiket kalau batal
				terapkan, alasan = siapPakai(player, jenis)
				if terapkan then
					terapkan()
				else
					ubah(player.UserId, function(d) d[jenis] += 1 end)
					beritahu(player, alasan)
				end
			else
				beritahu(player, "Gagal membaca tiket, coba lagi")
			end
			T.perbaruiHud(player)
		end
		kunci[player] = nil
	end

	local function setPilihan(player, nomorMap)
		local ok, d = ubah(player.UserId, function(d)
			if d.pilih < 1 then return false end
			-- waktu antre pertama dipertahankan, mengganti map tidak menggeser prioritas
			d.pilihan = { map = nomorMap, waktu = d.pilihan and d.pilihan.waktu or os.time() }
		end)
		if ok and d then beritahu(player, MAPS[nomorMap][1] .. " dipilih untuk pertandingan berikutnya") end
		T.perbaruiHud(player)
	end

	function T.pilihMap(player, nomorMap)
		if kunci[player] then return end
		kunci[player] = true
		if (cache[player.UserId] or kosong()).pilih > 0 then
			setPilihan(player, nomorMap)
		else
			niat[player] = { jenis = "pilih", map = nomorMap }
			tawarkan(player, "pilih")
		end
		kunci[player] = nil
	end

	-- pembeli diurutkan dari yang paling lama menunggu
	function T.antreanPilihan(peserta)
		local hasil = {}
		for _, p in peserta do
			local d = cache[p.UserId]
			if d and d.pilih > 0 and d.pilihan and MAPS[d.pilihan.map] then
				table.insert(hasil, { player = p, map = d.pilihan.map, waktu = d.pilihan.waktu })
			end
		end
		table.sort(hasil, function(a, b)
			if a.waktu ~= b.waktu then return a.waktu < b.waktu end
			return a.player.UserId < b.player.UserId
		end)
		return hasil
	end

	function T.pakaiPilihan(player, nomorMap)
		local ok, d = ubah(player.UserId, function(d)
			if d.pilih < 1 or not d.pilihan or d.pilihan.map ~= nomorMap then return false end
			d.pilih -= 1
			d.pilihan = nil
		end)
		T.perbaruiHud(player)
		return ok and d ~= nil
	end

	MarketplaceService.ProcessReceipt = function(info)
		local jenis
		for k, p in PRODUK do
			if p.id ~= 0 and p.id == info.ProductId then jenis = k end
		end
		if not jenis then return Enum.ProductPurchaseDecision.NotProcessedYet end
		local ok = ubah(info.PlayerId, function(d)
			if table.find(d.resi, info.PurchaseId) then return end -- sudah diberikan
			d[jenis] += 1
			table.insert(d.resi, info.PurchaseId)
			if #d.resi > 100 then table.remove(d.resi, 1) end
		end)
		if not ok then return Enum.ProductPurchaseDecision.NotProcessedYet end
		local player = Players:GetPlayerByUserId(info.PlayerId)
		if player then
			task.spawn(function()
				T.perbaruiHud(player)
				local n = niat[player]
				if not n or n.jenis ~= jenis then
					beritahu(player, "Tiket " .. PRODUK[jenis].nama .. " tersimpan")
					return
				end
				niat[player] = nil
				if jenis == "pilih" then
					setPilihan(player, n.map)
				elseif ikut[player] == n.d and n.d.nomor == n.nomor then
					T.gunakan(player, jenis)
				else
					beritahu(player, "Situasi sudah berubah, tiketmu disimpan")
				end
			end)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-------------------------------------------------------- AURA + EMOTE (Game Pass permanen)
	function T.punyaAura(userId)
		if aura[userId] then return true end
		if PASS_AURA.id == 0 then return false end
		local ok, punya = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, PASS_AURA.id)
		if ok and punya then aura[userId] = true end
		return aura[userId] == true
	end

	function T.beliAura(player)
		if T.punyaAura(player.UserId) then
			beritahu(player, "Kamu sudah punya Aura + Emote Podium")
		elseif PASS_AURA.id ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, PASS_AURA.id)
		elseif RunService:IsStudio() then
			aura[player.UserId] = true
			beritahu(player, "Mode tes Studio: aura aktif sampai server ditutup")
			T.perbaruiHud(player)
			task.spawn(segarkanPapan)
		else
			beritahu(player, "Aura belum dijual (ID Game Pass belum diisi)")
		end
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, dibeli)
		if not dibeli or id ~= PASS_AURA.id or id == 0 then return end
		-- event ini berasal dari client, jadi kepemilikan tetap diperiksa di server
		if T.punyaAura(player.UserId) then
			beritahu(player, "Aura + Emote Podium aktif permanen!")
			T.perbaruiHud(player)
			segarkanPapan()
		end
	end)

	-- peringatkan jika harga di Creator Hub berbeda dari harga yang ditampilkan
	task.spawn(function()
		local daftar = {
			{ PRODUK.skip, Enum.InfoType.Product }, { PRODUK.skipMap, Enum.InfoType.Product },
			{ PRODUK.pilih, Enum.InfoType.Product }, { PASS_AURA, Enum.InfoType.GamePass },
		}
		for _, d in daftar do
			local p, jenis = d[1], d[2]
			if p.id == 0 then continue end
			local ok, info = pcall(function() return MarketplaceService:GetProductInfoAsync(p.id, jenis) end)
			if ok and info and info.PriceInRobux ~= p.harga then
				warn(("Toko: harga %s di Creator Hub %s, seharusnya %d"):format(p.nama, tostring(info.PriceInRobux), p.harga))
			end
		end
	end)

	return T
end)()

---------------------------------------------------------------- EFEK AURA & EMOTE DI PODIUM
do
	local penari = {} -- [nomor podium] = { sendi, orb, mahkota, pusat }

	local function lepasAura(i)
		local a = penari[i]
		if not a then return end
		for _, s in a.sendi do
			if s.obj.Parent then s.obj[s.sifat] = s.asal end
		end
		a.folder:Destroy()
		penari[i] = nil
	end

	function pasangAuraPodium(i, aktif)
		local s = PODIUM[i]
		local model = s.patung
		local a = penari[i]
		if a and (not aktif or a.model ~= model) then lepasAura(i) end
		if not aktif or not model or penari[i] then return end
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root then return end

		local folder = Instance.new("Folder")
		folder.Name = "Aura"
		local sorot = Instance.new("Highlight")
		sorot.Adornee, sorot.FillTransparency, sorot.OutlineColor = model, 0.85, KUNING
		sorot.FillColor, sorot.DepthMode, sorot.Parent = PINK, Enum.HighlightDepthMode.Occluded, folder
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color, e.LightEmission = ColorSequence.new(KUNING, PINK), 1
		e.Rate, e.Lifetime, e.Speed = 35, NumberRange.new(1, 2), NumberRange.new(1, 3)
		e.SpreadAngle, e.Size, e.Parent = Vector2.new(180, 180), NumberSequence.new(0.8, 0), root
		local cahaya = Instance.new("PointLight")
		cahaya.Color, cahaya.Range, cahaya.Brightness, cahaya.Parent = KUNING, 14, 2, root

		local function hias(ukuran, warna)
			local p = part(folder, ukuran, root.Position, warna, Enum.Material.Neon)
			p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
			return p
		end
		local orb, mahkota = {}, {}
		for n = 1, 8 do
			orb[n] = hias(Vector3.one * 0.6, n % 2 == 0 and KUNING or PINK)
			orb[n].Shape = Enum.PartType.Ball
		end
		for n = 1, 5 do mahkota[n] = hias(Vector3.new(0.35, n % 2 == 1 and 1 or 0.6, 0.35), KUNING) end

		local sendi = {}
		for _, obj in model:GetDescendants() do
			local nama = obj.Name:gsub(" ", "")
			if nama == "RightShoulder" or nama == "LeftShoulder" or nama == "Neck" or nama == "Waist" then
				if obj:IsA("Motor6D") then
					table.insert(sendi, { nama = nama, obj = obj, sifat = "C0", asal = obj.C0 })
				elseif obj:IsA("AnimationConstraint") and obj.Attachment0 then
					table.insert(sendi, { nama = nama, obj = obj.Attachment0, sifat = "CFrame", asal = obj.Attachment0.CFrame })
				end
			end
		end
		folder.Parent = model
		penari[i] = { model = model, folder = folder, sendi = sendi, orb = orb, mahkota = mahkota,
			pusat = root.Position, efek = { e, cahaya } }
	end

	-- satu koneksi untuk semua patung. Emote "Tarian Mahkota"
	RunService.Heartbeat:Connect(function()
		local t = workspace:GetServerTimeNow()
		for i, a in penari do
			if not a.model.Parent then penari[i] = nil continue end
			for n, p in a.orb do
				local sudut = t * 1.8 + n * math.pi / 4
				p.Position = a.pusat + Vector3.new(math.cos(sudut) * 2.6, math.sin(t * 3 + n) * 1.8, math.sin(sudut) * 2.6)
			end
			for n, p in a.mahkota do
				local sudut = t * 1.2 + n * math.pi * 2 / 5
				p.Position = a.pusat + Vector3.new(math.cos(sudut) * 0.9, 3.4 + math.sin(t * 2) * 0.2, math.sin(sudut) * 0.9)
			end
			local gelombang = math.sin(t * 6)
			for _, s in a.sendi do
				local putar
				if s.nama == "RightShoulder" then putar = CFrame.Angles(0, 0, 2.4 + gelombang * 0.45)
				elseif s.nama == "LeftShoulder" then putar = CFrame.Angles(0, 0, -2.4 + gelombang * 0.45)
				elseif s.nama == "Waist" then putar = CFrame.Angles(0, math.sin(t * 3) * 0.45, gelombang * 0.08)
				else putar = CFrame.Angles(math.abs(gelombang) * 0.2, 0, math.sin(t * 3) * 0.15) end
				s.obj[s.sifat] = s.asal * putar
			end
		end
	end)
end

hiasanAktif, pasangAura = Toko.punyaAura, pasangAuraPodium

local function spin(peserta, terpakai, paksa)
	local sisa = {}
	for i in MAPS do
		if not terpakai[i] then table.insert(sisa, i) end
	end
	local pilih = paksa or TES_MAP or sisa[math.random(#sisa)]
	tulis(peserta, "besar", "")
	terpakai[pilih] = true
	local langkah = 20 + pilih  -- berhenti tepat di map terpilih
	for i = 1, langkah do
		sorotMap(peserta, (i - (langkah - pilih) - 1) % #MAPS + 1)
		task.wait(0.05 + (i / langkah) ^ 3 * 0.3)
	end
	task.wait(2.5)
	sorotMap(peserta, nil)
	return MAPS[pilih]
end

local gayaAktif = {} -- [player] = { att, vf }

local function lepasGaya(p)
	local g = gayaAktif[p]
	if g then
		g.att:Destroy()
		g.vf:Destroy()
		gayaAktif[p] = nil
	end
end

local function aturGaya(p, root, percepatan)
	if percepatan.Magnitude == 0 then lepasGaya(p) return end
	local g = gayaAktif[p]
	if not g or g.att.Parent ~= root then
		lepasGaya(p)
		local att = Instance.new("Attachment")
		att.Parent = root
		local vf = Instance.new("VectorForce")
		vf.Name, vf.Attachment0, vf.ApplyAtCenterOfMass = "GayaArena", att, true
		vf.RelativeTo = Enum.ActuatorRelativeTo.World
		vf.Parent = root
		g = { att = att, vf = vf }
		gayaAktif[p] = g
	end
	g.vf.Force = percepatan * root.AssemblyMass
end

local function setHud(p, kunci, teks)
	local l = gui[p] and gui[p][kunci]
	if l and l.Text ~= teks then l.Text = teks end
end

local function bersihkanPeserta(p)
	lepasGaya(p)
	setHud(p, "status", "")
	setHud(p, "waktu", "")
	gerakNormalPemain(p.Character)
end

local function keluarkan(p, pesan)
	ikut[p] = nil
	bersihkanPeserta(p)
	tulis({ p }, "info", "")
	beritahu(p, pesan)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then task.spawn(pindah, p, posLobby()) end
end

local function mainStage(mode, peserta, kuota, judul, terpakai, paksa, final)
	local map = spin(peserta, terpakai, paksa)
	local m = bangunMap(mode, map[1])
	local stage = { m = m, selesai = {}, kuota = kuota, final = final, jalan = false }
	local selesai = stage.selesai
	local koneksi
	local sudahWarn = {}

	local function tombolSkip(n)
		local pad = m.cek[n].pad
		for i, info in { { "skip", Enum.KeyCode.E }, { "skipMap", Enum.KeyCode.F } } do
			local pp = Instance.new("ProximityPrompt")
			pp.ActionText, pp.ObjectText = "Pakai / Beli", Toko.teksHarga(info[1])
			pp.KeyboardKeyCode, pp.UIOffset = info[2], Vector2.new(0, (i - 1) * 80)
			pp.HoldDuration, pp.MaxActivationDistance, pp.RequiresLineOfSight = 0.6, n == 0 and 22 or 11, false
			pp.Parent = pad
			pp.Triggered:Connect(function(player)
				local d = ikut[player]
				if d and d.stage == stage and (info[1] == "skipMap" or d.nomor == n) then Toko.gunakan(player, info[1]) end
			end)
		end
	end

	function stage.lewati(player)
		table.insert(selesai, player)
		ikut[player] = nil
		bersihkanPeserta(player)
		task.spawn(pindah, player, posLobby())
		tulis({ player }, "besar", "MAP DILEWATI - LOLOS! #" .. #selesai)
		task.delay(3, tulis, { player }, "besar", "")
	end

	local function lolos(p)
		table.insert(selesai, p)
		ikut[p] = nil
		bersihkanPeserta(p)
		task.spawn(pindah, p, posLobby())
		tulis({ p }, "besar", "LOLOS! #" .. #selesai)
		task.delay(3, tulis, { p }, "besar", "")
	end

	local function langkah(dt)
		local t = workspace:GetServerTimeNow()
		local orang = {}
		for _, p in peserta do
			local d = ikut[p]
			if not d or d.stage ~= stage then continue end
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if d.bertahan and (char ~= d.char or not hum or hum.Health <= 0) then
				keluarkan(p, "Tereliminasi saat bertahan")
				continue
			end
			if not root or not hum or hum.Health <= 0 then continue end
			table.insert(orang, { p = p, d = d, char = char, root = root, hum = hum, pos = root.Position,
				gaya = Vector3.zero, lompat = LOMPAT_NORMAL, lari = LARI_NORMAL })
		end

		for _, zn in m.zona do
			for _, o in orang do
				local j = o.pos - zn.part.Position
				local h = zn.part.Size / 2
				if math.abs(j.X) < h.X + 1 and math.abs(j.Z) < h.Z + zn.lebih and j.Y > 0 and j.Y < 8 then
					o.lompat, o.lari = zn.lompat or o.lompat, zn.lari or o.lari
				end
			end
		end

		for i, f in m.animasi do
			local ok, err = pcall(f, t, orang, dt)
			if not ok and not sudahWarn[i] then
				sudahWarn[i] = true
				warn("Animasi arena " .. map[1] .. ": " .. tostring(err))
			end
		end

		for _, o in orang do
			local d, p, pos = o.d, o.p, o.pos
			local dasar
			if d.bertahan then
				dasar = m.pusatBertahan.Y
			else
				dasar = m.cek[d.nomor].pos.Y
				local depan = m.cek[d.nomor + 1]
				if depan then dasar = math.min(dasar, depan.pos.Y) end
			end
			local kena = o.gagal or pos.Y < dasar - 30
			-- 2 detik kebal saat baru tiba di arena bertahan
			if not (d.bertahan and t - d.bertahan < 2) then
				for _, b in m.bahaya do
					if not b:GetAttribute("Mati") then
						local j = b.CFrame:PointToObjectSpace(pos)
						local h = b.Size / 2
						if math.abs(j.X) < h.X + 0.8 and math.abs(j.Y) < h.Y + 3.1 and math.abs(j.Z) < h.Z + 0.8 then kena = true end
					end
				end
			end
			if kena then
				if d.bertahan then
					keluarkan(p, "Tereliminasi saat bertahan")
				else
					lepasGaya(p)
					o.root.AssemblyLinearVelocity = Vector3.zero
					o.char:PivotTo(CFrame.lookAlong(d.cek, Vector3.zAxis))
				end
				continue
			end

			if o.hum.JumpHeight ~= o.lompat then o.hum.JumpHeight = o.lompat end
			if o.hum.WalkSpeed ~= o.lari then o.hum.WalkSpeed = o.lari end
			aturGaya(p, o.root, o.gaya)

			if d.bertahan then
				local sisa = math.max(0, math.ceil(LAMA_BERTAHAN - (t - d.bertahan)))
				setHud(p, "waktu", ("⏱ BERTAHAN %d:%02d"):format(sisa // 60, sisa % 60))
				if t - d.bertahan >= LAMA_BERTAHAN and #selesai < kuota then lolos(p) end
				continue
			end

			for n = TANTANGAN_PER_STAGE, d.nomor + 1, -1 do
				local c = m.cek[n]
				local j = pos - c.pos
				if math.abs(j.X) < c.setengah and math.abs(j.Z) < c.setengah and j.Y > 0 and j.Y < 8 then
					d.nomor, d.cek = n, c.pos + Vector3.new(0, 4, 0)
					break
				end
			end
			if d.nomor == TANTANGAN_PER_STAGE then
				d.bertahan, d.char = t, o.char
				local sudut = math.random() * math.pi * 2
				local tujuan = m.pusatBertahan + Vector3.new(math.cos(sudut) * 12, 4, math.sin(sudut) * 12)
				lepasGaya(p)
				o.root.AssemblyLinearVelocity = Vector3.zero
				o.char:PivotTo(CFrame.lookAlong(tujuan, Vector3.zAxis))
				setHud(p, "status", "Lompati palang dan hindari benda jatuh")
			else
				local status = "Tantangan " .. (d.nomor + 1) .. "/" .. TANTANGAN_PER_STAGE .. ": " .. m.cek[d.nomor].nama
				if o.status then status ..= " | " .. o.status end
				setHud(p, "status", status)
			end
		end
	end

	local ok, err = pcall(function()
		for n = 0, TANTANGAN_PER_STAGE - 1 do tombolSkip(n) end
		for i, p in peserta do
			ikut[p] = { cek = Vector3.new(m.x + (i - 1) % 8 * 4 - 14, Y + 4, -10 - math.floor((i - 1) / 8) * 6),
				nomor = 0, skip = 0, stage = stage }
			pindah(p, ikut[p].cek)
		end
		for i = 3, 1, -1 do
			tulis(peserta, "besar", tostring(i))
			task.wait(1)
		end
		tulis(peserta, "besar", "GO!")
		m.gerbang:Destroy()
		task.delay(1, tulis, peserta, "besar", "")
		stage.jalan = true
		koneksi = RunService.Heartbeat:Connect(langkah)

		while #selesai < kuota do
			local masihBisa = 0
			for _, p in aktif(peserta) do
				if ikut[p] then masihBisa += 1 end
			end
			if masihBisa == 0 then break end
			tulis(aktif(peserta), "info", judul .. " | " .. map[1] .. " | Lolos " .. #selesai .. "/" .. kuota
				.. " | ketik ;lobby untuk menyerah")
			task.wait(0.25)
		end
	end)

	-- pembersihan selalu dijalankan, juga kalau terjadi error
	stage.jalan = false
	if koneksi then koneksi:Disconnect() end
	for _, p in peserta do
		local masih = ikut[p] ~= nil
		ikut[p] = nil
		bersihkanPeserta(p)
		if masih and p.Parent == Players then pindah(p, posLobby()) end
	end
	m.folder:Destroy()
	table.clear(m.animasi)
	table.clear(m.bahaya)
	table.clear(m.zona)
	if not ok then error(err) end
	return aktif(selesai)
end

local function mulaiMatch(mode)
	jalan[mode] = true
	local semua = table.clone(antre[mode])
	table.clear(antre[mode])
	updateAntrean(mode)

	local ok, err = pcall(function()
		local peserta = semua
		local terpakai = {}
		local pilihan = Toko.antreanPilihan(semua)
		local juara
		for stage, kuota in mode.lolos do
			peserta = aktif(peserta)
			if #peserta == 0 then return end
			-- pembeli "Pilih Map": satu pembeli per stage, yang paling lama menunggu lebih dulu
			local paksa
			for i, info in pilihan do
				if table.find(peserta, info.player) and not terpakai[info.map] and Toko.pakaiPilihan(info.player, info.map) then
					paksa = info.map
					tulis(peserta, "info", "Map dipilih oleh " .. info.player.DisplayName)
					table.remove(pilihan, i)
					break
				end
			end
			-- kalau ada yang keluar (atau mode tes), tetap minimal 1 gugur / 1 lolos
			local q = math.max(1, math.min(kuota, #peserta - 1))
			local lolos = mainStage(mode, peserta, q, mode.id .. " Stage " .. stage .. "/" .. #mode.lolos,
				terpakai, paksa, stage == #mode.lolos)

			local nama = {}
			for i, p in lolos do nama[i] = i .. ". " .. p.DisplayName end
			local teks = #lolos == 0 and "Tidak ada yang lolos"
				or (stage == #mode.lolos and "👑 JUARA 👑\n" or "LOLOS SELEKSI\n") .. table.concat(nama, "\n")
			tulis(aktif(semua), "besar", teks)
			task.wait(6)
			tulis(aktif(semua), "besar", "")
			tulis(aktif(semua), "info", "")
			peserta = lolos
			if stage == #mode.lolos then juara = lolos[1] end
		end
		if juara and juara.Parent == Players and not menyerah[juara] then
			tambahCrown(juara, mode.id)
		end
	end)
	if not ok then warn(err) end

	for _, p in semua do ikut[p], menyerah[p] = nil, nil end
	local arena = workspace:FindFirstChild("Arena" .. mode.id)
	if arena then arena:Destroy() end
	jalan[mode] = false
	updateAntrean(mode)
end

local sibuk = {}  -- pemain yang sedang terdaftar di match

local hitung = {}  -- [mode] = true selama hitung mundur antrean

local function mulaiHitung(mode)
	if hitung[mode] then return end
	hitung[mode] = true
	task.spawn(function()
		local sisa = HITUNG_ANTRE
		while sisa > 0 and #antre[mode] > 0 and #antre[mode] < mode.butuh do
			updateAntrean(mode, sisa)
			tulis(antre[mode], "info", mode.id .. " Crown mulai dalam " .. sisa .. " detik (" .. #antre[mode] .. "/" .. mode.butuh .. ")")
			task.wait(1)
			sisa -= 1
		end
		hitung[mode] = nil
		if #antre[mode] == 0 then updateAntrean(mode) return end
		local daftar = table.clone(antre[mode])
		for _, p in daftar do sibuk[p] = true end
		mulaiMatch(mode)
		for _, p in daftar do sibuk[p] = nil end
	end)
end

for i, mode in MODES do
	antre[mode] = {}
	local pad = part(lobby, Vector3.new(16, 1, 16), Vector3.new((i - 2) * 30, Y + 0.5, 10), mode.warna, Enum.Material.Neon)
	papanMode[mode] = papan(pad, "")
	pad:FindFirstChildOfClass("BillboardGui").StudsOffset = Vector3.new(0, 8, 0)
	updateAntrean(mode)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Gabung / Keluar", mode.id .. " Crown"
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = 10, false, pad
	prompt.Triggered:Connect(function(player)
		if sibuk[player] or jalan[mode] then return end
		local lama = keluarAntre(player)
		if lama == mode then tulis({ player }, "info", "") return end
		if #antre[mode] >= mode.butuh then return end
		table.insert(antre[mode], player)
		updateAntrean(mode)
		mulaiHitung(mode)
	end)
end

---------------------------------------------------------------- KIOS TOKO DI LOBBY
do
	local function kios(pos, warna, teks, aksi, objek, f)
		local p = part(lobby, Vector3.new(7, 1, 7), pos, warna, Enum.Material.Neon)
		local l = papan(p, teks)
		l.Parent.Size, l.Parent.StudsOffset, l.Parent.MaxDistance = UDim2.fromScale(8, 3), Vector3.new(0, 3.5, 0), 60
		local pp = Instance.new("ProximityPrompt")
		pp.ActionText, pp.ObjectText = aksi, objek
		pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.HoldDuration, pp.Parent = 6, false, 0.5, p
		pp.Triggered:Connect(f)
	end
	for i, info in MAPS do
		local pos = Vector3.new(50 + (i - 1) % 2 * 13, Y + 0.5, -8 + (i - 1) // 2 * 12)
		kios(pos, info[2].warna[1], info[1] .. "\n" .. PRODUK.pilih.harga .. " Robux", "Pilih map", Toko.teksHarga("pilih"),
			function(player) Toko.pilihMap(player, i) end)
	end
	kios(Vector3.new(24, Y + 0.5, 46), KUNING, PASS_AURA.nama .. "\n" .. PASS_AURA.harga .. " Robux", "Beli / Cek",
		PASS_AURA.nama, Toko.beliAura)
	local daftar = part(lobby, Vector3.new(1, 1, 1), Vector3.new(44, Y + 4, 46), KUNING)
	daftar.Transparency, daftar.CanCollide = 1, false
	local l = papan(daftar, ("TOKO CROWN\n%s: %d Robux\n%s: %d Robux\n%s: %d Robux\n%s: %d Robux"):format(
		PRODUK.skip.nama, PRODUK.skip.harga, PRODUK.skipMap.nama, PRODUK.skipMap.harga,
		PRODUK.pilih.nama, PRODUK.pilih.harga, PASS_AURA.nama, PASS_AURA.harga))
	l.Parent.Size, l.Parent.StudsOffset = UDim2.fromScale(14, 8), Vector3.zero
end

---------------------------------------------------------------- PINDAH LOBBY <-> OBBY CHECKPOINT
local function lepasSenjata(player)
	for _, wadah in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, t in wadah:GetChildren() do
			if t:IsA("Tool") then t:Destroy() end
		end
	end
end

local function gerakNormal(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.UseJumpPower = false
		hum.JumpHeight, hum.WalkSpeed = LOMPAT_NORMAL, LARI_NORMAL
	end
end

local function keLobby(player)
	if not diObby[player] then return end
	diObby[player], siap[player] = nil, nil
	lepasSenjata(player)
	gerakNormal(player.Character)
	pindah(player, posLobby())
end

local function keObby(player)
	if sibuk[player] or diObby[player] then return end
	keluarAntre(player)
	diObby[player] = true
	tulis({ player }, "info", "")
	pindahCheckpoint(player, progress[player])
	for nama in pairs(milik[player] or {}) do pasang(player, nama) end
end

local function tombol(p, aksi, objek, f)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText, pp.ObjectText = aksi, objek
	pp.MaxActivationDistance, pp.RequiresLineOfSight, pp.Parent = 10, false, p
	pp.Triggered:Connect(f)
end

local padObby = part(lobby, Vector3.new(14, 1, 14), Vector3.new(38, Y + 0.5, -30), PINK, Enum.Material.Neon)
papan(padObby, "OBBY CHECKPOINT\n2 World")
tombol(padObby, "Main", "Obby Checkpoint", keObby)

-- tombol pulang di dekat START tiap world (juga bisa ketik ;lobby di chat)
for _, i in ipairs(awalWorld) do
	local cp = checkpoints[i].pos
	local pulang = part(map, Vector3.new(3, 4, 1), cp + Vector3.new(5, 2, -5), HIJAU, Enum.Material.Neon)
	papan(pulang, "KE LOBBY")
	pulang:FindFirstChildOfClass("BillboardGui").Size = UDim2.fromScale(6, 2)
	tombol(pulang, "Kembali", "Lobby", keLobby)
end

---------------------------------------------------------------- PEMAIN
local mulai = checkpoints[TES_CHECKPOINT]

local function onPlayer(player)
	if progress[player] then return end
	progress[player] = TES_CHECKPOINT

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, data in ipairs({ { "Poin", 0 }, { "World", mulai.world }, { "Stage", mulai.stage } }) do
		local v = Instance.new("IntValue")
		v.Name, v.Value, v.Parent = data[1], data[2], stats
	end
	stats.Parent = player

	local screen = Instance.new("ScreenGui")
	screen.ResetOnSpawn = false
	gui[player] = {
		info = label(screen, UDim2.new(1, 0, 0, 30), UDim2.fromScale(0, 0.08)),
		besar = label(screen, UDim2.fromScale(0.6, 0.4), UDim2.fromScale(0.2, 0.2)),
		status = label(screen, UDim2.new(1, 0, 0, 22), UDim2.fromScale(0, 0.84)),
		waktu = label(screen, UDim2.new(1, 0, 0, 40), UDim2.fromScale(0, 0.21)),
	}
	local labelToko = label(screen, UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -20))
	task.spawn(Toko.muat, player, labelToko)
	local batas = Instance.new("UITextSizeConstraint")
	batas.MaxTextSize, batas.Parent = 48, gui[player].besar
	notif[player] = label(screen, UDim2.new(1, 0, 0, 30), UDim2.fromScale(0, 0.15))
	notif[player].TextColor3 = KUNING
	buatLayarSpin(player, screen)
	screen.Parent = player:WaitForChild("PlayerGui")
	task.spawn(cekGamepass, player)

	local function onCharacter(char)
		char:WaitForChild("HumanoidRootPart")
		char:WaitForChild("Humanoid")
		task.wait(0.2)
		gerakNormal(char)
		if ikut[player] then
			pindah(player, ikut[player].cek)
		elseif diObby[player] then
			pindahCheckpoint(player, progress[player])
			for nama in pairs(milik[player] or {}) do pasang(player, nama) end
		else
			pindah(player, posLobby())
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then task.spawn(onCharacter, player.Character) end
	player.Chatted:Connect(function(pesan)
		if pesan:lower() ~= ";lobby" then return end
		if ikut[player] then
			menyerah[player], ikut[player] = true, nil
			bersihkanPeserta(player)
			tulis({ player }, "info", "")
			pindah(player, posLobby())
		else
			keLobby(player)
		end
	end)

	if simpan then
		local ok, data = pcall(function() return simpan:GetAsync(tostring(player.UserId)) end)
		if ok and data then tampilkanCrown(player, data) end
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(p)
	keluarAntre(p)
	gui[p], ikut[p], sibuk[p], diObby[p], layarSpin[p] = nil, nil, nil, nil, nil
	progress[p], siap[p], milik[p], notif[p] = nil, nil, nil, nil
	lepasGaya(p)
	Toko.keluar(p)
end)

task.spawn(function()
	while true do
		segarkanPapan()
		task.wait(90)
	end
end)
end

---------------------------------------------------------------- TAMAN LOBBY
do
local RunService = game:GetService("RunService")
local Y = 100
local acak = Random.new(7)

local taman = Instance.new("Folder")
taman.Name, taman.Parent = "TamanLobby", workspace

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local function part(size, cf, warna, material, padat)
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Color = true, size, cf, warna
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery = padat == true, false, false
	p.CastShadow = size.Magnitude > 4
	p.Parent = taman
	return p
end

local function bola(d, pos, warna, material)
	local p = part(Vector3.one * d, CFrame.new(pos), warna, material)
	p.Shape = Enum.PartType.Ball
	return p
end

-- hamparan rumput
part(Vector3.new(140, 0.2, 120), CFrame.new(0, Y + 0.05, 0), rgb(86, 160, 66), Enum.Material.Grass)

-- area yang dibiarkan kosong: {x, z, setengah lebar, setengah panjang}
local KOSONG = { { 0, -30, 9, 9 }, { -30, 10, 10, 10 }, { 0, 10, 10, 10 }, { 30, 10, 10, 10 },
	{ 38, -30, 9, 9 }, { -44, 45, 22, 6 }, { -12, 45, 11, 7 },
	{ 56.5, 16, 11, 30 }, { 24, 46, 6, 6 } }
local function kosong(x, z)
	for _, k in KOSONG do
		if math.abs(x - k[1]) < k[3] and math.abs(z - k[2]) < k[4] then return true end
	end
	return false
end
local function titik()
	local x, z
	repeat x, z = acak:NextNumber(-68, 68), acak:NextNumber(-58, 58) until not kosong(x, z)
	return x, z
end

-- rumput bergerak
local bilah, asal, fase = {}, {}, {}
for n = 1, 320 do
	local x, z = titik()
	local goyang = n <= 80  -- hanya sebagian yang bergerak, supaya server ringan
	for _ = 1, 2 do
		local tinggi = acak:NextNumber(0.8, 1.8)
		local cf = CFrame.new(x + acak:NextNumber(-0.5, 0.5), Y, z + acak:NextNumber(-0.5, 0.5))
			* CFrame.Angles(0, acak:NextNumber(0, 6.28), 0)
		local w = Instance.new("WedgePart")
		w.Anchored, w.CanCollide, w.CanTouch, w.CanQuery, w.CastShadow = true, false, false, false, false
		w.Size = Vector3.new(0.12, tinggi, 0.35)
		w.Color = rgb(70 + acak:NextInteger(0, 50), 150 + acak:NextInteger(0, 50), 50)
		w.CFrame = cf * CFrame.new(0, tinggi / 2, 0)
		w.Parent = taman
		if goyang then
			table.insert(bilah, w)
			table.insert(asal, cf)
			table.insert(fase, x * 0.15 + z * 0.1)
		end
	end
end

-- bunga
local BUNGA = { rgb(255, 102, 204), rgb(245, 205, 48), rgb(242, 243, 243), rgb(196, 40, 28), rgb(170, 130, 255) }
for _ = 1, 60 do
	local x, z = titik()
	part(Vector3.new(0.15, 1, 0.15), CFrame.new(x, Y + 0.5, z), rgb(60, 130, 50))
	bola(0.7, Vector3.new(x, Y + 1.2, z), BUNGA[acak:NextInteger(1, #BUNGA)])
end

-- pohon
local function pohon(x, z, skala)
	local batang = part(Vector3.new(8, 2.2, 2.2) * skala,
		CFrame.new(x, Y + 4 * skala, z) * CFrame.Angles(0, 0, math.pi / 2), rgb(105, 70, 40), Enum.Material.Wood, true)
	batang.Shape = Enum.PartType.Cylinder
	for _, d in { { 0, 10, 0, 8 }, { -3, 8.5, 1, 5.5 }, { 3, 8.5, -1, 5.5 }, { 0, 8.5, 3, 5 }, { 0, 13, 0, 5 } } do
		bola(d[4] * skala, Vector3.new(x, Y, z) + Vector3.new(d[1], d[2], d[3]) * skala,
			rgb(50 + acak:NextInteger(0, 30), 135 + acak:NextInteger(0, 30), 55), Enum.Material.Grass)
	end
end
for _, t in { { -63, -50 }, { -63, -25 }, { -63, 0 }, { -63, 22 }, { 63, -50 }, { 63, 45 },
	{ 8, 52 }, { 28, 54 }, { 46, 52 }, { -36, -50 }, { -16, -53 }, { 18, -52 } } do
	pohon(t[1], t[2], acak:NextNumber(0.85, 1.2))
end

-- kupu-kupu
local kupu = {}
for i = 1, 8 do
	local warna = BUNGA[(i - 1) % #BUNGA + 1]
	local x, z = titik()
	kupu[i] = {
		badan = part(Vector3.new(0.2, 0.2, 1), CFrame.new(), rgb(30, 30, 30)),
		kiri = part(Vector3.new(1.1, 0.06, 1), CFrame.new(), warna, Enum.Material.Neon),
		kanan = part(Vector3.new(1.1, 0.06, 1), CFrame.new(), warna, Enum.Material.Neon),
		pusat = Vector3.new(x * 0.8, Y + acak:NextNumber(3, 7), z * 0.8),
		r = acak:NextNumber(4, 10), v = acak:NextNumber(0.5, 1), f = acak:NextNumber(0, 6.28),
	}
end

local function posKupu(k, t)
	local a = t * k.v + k.f
	return k.pusat + Vector3.new(math.cos(a) * k.r, math.sin(a * 3) * 1.2, math.sin(a * 1.4) * k.r)
end

-- animasi di server, dibatasi 12 kali per detik
local jeda = 0
RunService.Heartbeat:Connect(function(dt)
	jeda += dt
	if jeda < 1 / 12 then return end
	jeda = 0
	local now = os.clock()
	for i, w in bilah do
		local miring = math.sin(now * 2 + fase[i]) * 0.25
		w.CFrame = asal[i] * CFrame.Angles(miring, 0, miring * 0.5) * CFrame.new(0, w.Size.Y / 2, 0)
	end
	for _, k in kupu do
		local cf = CFrame.lookAt(posKupu(k, now), posKupu(k, now + 0.1))
		local kepak = math.sin(now * 14 + k.f)
		k.badan.CFrame = cf
		k.kiri.CFrame = cf * CFrame.Angles(0, 0, -kepak) * CFrame.new(-0.6, 0, 0)
		k.kanan.CFrame = cf * CFrame.Angles(0, 0, kepak) * CFrame.new(0.6, 0, 0)
	end
end)
end
