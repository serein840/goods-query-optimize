-- ============================================================
-- 命令行手动验证记录
-- benchmark.py 只脚本化了 name 单列索引的对比；
-- 联合索引与深分页在 MySQL 客户端手动执行，SQL 与实测结果如下，可原样复现。
-- 执行：mysql -uroot -p --default-character-set=utf8mb4 < benchmark.sql
-- ============================================================

use practice_big;

-- ========== 实验 1：品牌 + 价格区间（联合索引） ==========

-- 1.1 优化前：brand_name / price 上无二级索引
explain select * from tb_sku
where brand_name = '华为' and price between 1000 and 2000;
-- 结果：type=ALL，key=NULL，rows≈2,904,161（全表扫描）

-- 1.2 建联合索引（等值列在前，范围列在后）
create index idx_brand_price on tb_sku(brand_name, price);

-- 1.3 优化后
explain select * from tb_sku
where brand_name = '华为' and price between 1000 and 2000;
-- 结果：type=range，key=idx_brand_price，rows≈57,330（索引范围扫描）


-- ========== 实验 2：深分页 ==========

-- 2.1 offset 分页（优化前）
explain analyze
select * from tb_sku order by id limit 2000000, 10;
-- 结果：actual time≈2570 ms（约 2.57 秒），主键索引扫描约 200 万行后再跳过 offset

-- 2.2 游标分页（优化后）
explain analyze
select * from tb_sku where id > 2000000 order by id limit 10;
-- 结果：actual time≈0.13 ms，主键索引范围扫描，直接定位到 id > 2000000


-- ========== 实验 3：索引失效验证 ==========

-- 3.1 左模糊：用不上索引
explain select * from tb_sku where name like '%000000';
-- 结果：type=ALL，key=NULL（全表扫描）

-- 3.2 隐式类型转换：phone 是 varchar，列传数字触发类型转换
explain select * from tb_sku where phone = 13800000000;
-- 结果：type=ALL，key=NULL（全表扫描）

-- 3.3 索引列上做运算
explain select * from tb_sku where id + 1 = 100;
-- 结果：type=ALL，key=NULL（全表扫描）
