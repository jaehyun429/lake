-- 마켓 상품 목록. Id = 개발자 상품 ID, Price = 가격을 불러오기 전에 잠깐 보이는 값
local Config = require(script.Parent.Config)

local catalog = {
	{ Key = "Sleep", Id = 3739010680, Name = "진혼 부적", Detail = "귀신을 20초간 재웁니다\n팀 전체 적용", Price = 29 },
	{ Key = "Ward", Id = 3739010877, Name = "액막이 버선", Detail = "구매 즉시 보호\n다음 덫 1회 무시", Price = 15 },
	{ Key = "Vision", Id = 3739011130, Name = "영안", Detail = "나에게만 야간투시\n20초 동안 적용", Price = 24 },
	{ Key = "Refill", Id = 3739012094, Name = "샘물 부적", Detail = "빈 양동이를 즉시 채움\n항아리까지 직접 운반", Price = 99 },
}
-- 놀래키기: Config.Prank.ProductId 를 넣었을 때만 마켓에 올라감
if Config.Prank.Enabled and Config.Prank.ProductId > 0 then
	table.insert(catalog, {
		Key = "Prank",
		Id = Config.Prank.ProductId,
		Name = "놀래키기",
		Detail = "팀원 모두의 화면에\n귀신 얼굴을 띄웁니다",
		Price = Config.Prank.Price,
	})
end

return catalog
