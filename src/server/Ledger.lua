-- Independent expected counts. Only successful server mutations advance them.
local Ledger={}
local books=setmetatable({},{__mode="k"})
local function book(p)
	if not books[p] then books[p]={counts={},history={},rates={}} end
	return books[p]
end
local function flag(p,kind,n,reason)
	require(script.Parent.Guard).signal(p,kind,n,reason)
end
function Ledger.reset(p,items)
	book(p).counts=table.clone(items)
end
function Ledger.valid(p,id,n)
	if type(n)=="number" and n>0 and n<=2147483647 and n%1==0 then return true end
	flag(p,"Inventory",1,"Invalid amount "..tostring(id))
	return false
end
function Ledger.check(p,items)
	local expected=book(p).counts
	for id,count in items do
		local balance=expected[id] or 0
		if count~=balance then
			items[id]=if balance>0 then balance else nil
			flag(p,"Inventory",math.abs(count-balance),"Balance mismatch "..id)
		end
	end
	for id,count in expected do
		if items[id]==nil then
			items[id]=count
			flag(p,"Inventory",count,"Missing balance "..id)
		end
	end
end
function Ledger.note(p,kind,id,n,balance)
	local b=book(p)
	table.insert(b.history,{os.time(),kind,id,n,balance})
	if #b.history>24 then table.remove(b.history,1) end
end
function Ledger.change(p,id,delta,reason)
	local b=book(p)
	local value=(b.counts[id] or 0)+delta
	b.counts[id]=if value>0 then value else nil
	Ledger.note(p,reason,id,delta,value)
	if delta>0 then
		local r=b.rates[id]
		if not r or os.clock()-r.start>5 then
			r={start=os.clock(),total=0,adds=0}
			b.rates[id]=r
		end
		r.total+=delta
		r.adds+=1
		if r.total>=150 and r.adds>=5 and not r.logged then
			r.logged=true
			flag(p,"Supply",r.total,"Repeated grants "..id)
		end
	end
end
function Ledger.transfer(p,id,delta,kind)
	local b=book(p)
	Ledger.note(p,kind,id,delta,b.counts[id] or 0)
	local now=os.clock()
	local r=b.flow
	if not r or now-r.start>12 then
		r={start=now,total=0,turns=0,last={}}
		b.flow=r
	end
	r.total+=math.abs(delta)
	if (r.last[id] or 0)*delta<0 then r.turns+=1 end
	r.last[id]=delta
	if r.turns>=8 and r.total>=40 and not r.logged then
		r.logged=true
		flag(p,"Trading",r.total,"Rapid reversals "..id)
	end
end
function Ledger.history(p)
	return table.clone(book(p).history)
end
return Ledger
