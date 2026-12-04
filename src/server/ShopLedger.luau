-- Durable receipt record + pending index. Effects are only delivered by the server.
local Ledger = {}
Ledger.__index = Ledger
function Ledger.new(receipts, pending, owner)
	return setmetatable({ receipts = receipts, pending = pending, owner = owner, applied = {}, busy = {} }, Ledger)
end
function Ledger:list(userId)
	local ok, data = pcall(function()
		return self.pending:GetAsync("u" .. userId)
	end)
	return ok, if type(data) == "table" then data else {}
end
function Ledger:process(info, canApply, apply)
	local id = tostring(info.PurchaseId)
	if self.busy[id] then
		return false
	end
	self.busy[id] = true
	local ok, result = pcall(function()
		-- Index first: disconnects and invalid gameplay states can recover on the next join.
		self.pending:UpdateAsync("u" .. info.PlayerId, function(old)
			old = old or {}
			old[id] = { ProductId = info.ProductId, PlayerId = info.PlayerId, PurchaseId = id }
			return old
		end)
		local eligible = canApply()
		local record = self.receipts:UpdateAsync("r" .. id, function(old)
			if old and old.Done then
				return old
			end
			if old and (old.PlayerId ~= info.PlayerId or old.ProductId ~= info.ProductId) then
				error("receipt identity mismatch")
			end
			old = old or { PlayerId = info.PlayerId, ProductId = info.ProductId }
			if eligible and (not old.Owner or old.Owner == self.owner or (old.Lease or 0) < os.time()) then
				old.Owner = self.owner
				old.Lease = os.time() + 120
			end
			return old
		end)
		if not record.Done then
			if record.Owner ~= self.owner then
				return false
			end
			if not self.applied[id] then
				if not canApply() then
					return false
				end
				-- This callback must not yield: state is checked again after DataStore calls.
				if not apply() then
					return false
				end
				self.applied[id] = true
			end
			record = self.receipts:UpdateAsync("r" .. id, function(old)
				if not old or old.Owner ~= self.owner then
					return nil
				end
				old.Done = true
				old.CompletedAt = os.time()
				old.Lease = nil
				return old
			end)
			if not record or not record.Done then
				return false
			end
		end
		self.pending:UpdateAsync("u" .. info.PlayerId, function(old)
			old = old or {}
			old[id] = nil
			return old
		end)
		self.applied[id] = nil
		return true
	end)
	self.busy[id] = nil
	if not ok then
		warn("[DeadLake Shop] Receipt save will retry", result)
		return false
	end
	return result == true
end
return Ledger
