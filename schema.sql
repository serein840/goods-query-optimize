-- ============================================================
-- 08 · 大数据集（索引练习）
-- 规模：约 300 万行商品数据
-- 用途：explain / 最左前缀 / 索引失效 / 覆盖索引 / 性能对比
-- ------------------------------------------------------------
-- ⚠️ 导入需要 3~8 分钟，期间没有任何输出是正常的，别以为卡死了
-- ⚠️ 导入后占用空间约 500MB ~ 1GB（数据在 MySQL Data 目录）
-- ⚠️ 本文件会先 DROP 掉同名的 practice_big 库
-- ------------------------------------------------------------
-- 导入方式（推荐命令行，Workbench 一次执行 300 万行容易超时）：
--   mysql -uroot -p --default-character-set=utf8mb4 < schema.sql
-- ------------------------------------------------------------
-- 重要：本文件【不建任何索引】，索引全部留给你自己练
--       只保留主键 id（自增），因为要对比"主键索引 vs 二级索引"
-- ============================================================

drop database if exists practice_big;
create database practice_big default charset utf8mb4;
use practice_big;


-- ============================================================
-- 辅助表：数字 0~9（用完就删）
-- ============================================================
create table nums (n int);
insert into nums values (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);


-- ============================================================
-- 主表：tb_sku（商品表）
-- 字段说明：
--   id             自增主键（聚集索引）
--   name           商品名，几百种前缀 + 数字，用来练单列索引和模糊查询
--   price          价格，用来练范围查询和联合索引
--   num            库存
--   brand_name     品牌（10 种），用来练联合索引最左前缀
--   category1_name 一级分类（5 种）
--   category2_name 二级分类（3 种）
--   phone          联系电话（varchar 类型，专门用来练隐式类型转换）
--   status         状态（'1' 占 80%，'0' 占 20%），用来练区分度低的索引
--   create_time    创建时间，用来练时间范围查询
-- ============================================================
create table tb_sku (
    id             bigint primary key auto_increment,
    name           varchar(100) not null comment '商品名',
    price          decimal(10,2)         comment '价格',
    num            int                   comment '库存',
    brand_name     varchar(50)           comment '品牌',
    category1_name varchar(50)           comment '一级分类',
    category2_name varchar(50)           comment '二级分类',
    phone          varchar(20)           comment '联系电话（字符串）',
    status         char(1)               comment '状态 1上架 0下架',
    create_time    datetime              comment '创建时间'
) engine = InnoDB default charset = utf8mb4
  comment = '商品表（300万行，索引练习用）';


-- ============================================================
-- 第 1 批：生成 100 万行（10 的 6 次方）
-- 原理：nums 自连接 6 次 = 10 × 10 × 10 × 10 × 10 × 10 = 1,000,000 行
-- ============================================================
insert into tb_sku
    (name, price, num, brand_name, category1_name, category2_name, phone, status, create_time)
select
    concat('商品', a.n, b.n, c.n, d.n, e.n, f.n),
    round(rand() * 10000, 2),
    floor(rand() * 1000),
    elt(1 + floor(rand() * 10),
        '华为', '小米', '苹果', 'OPPO', 'vivo', '荣耀', '三星', '魅族', '一加', 'realme'),
    elt(1 + floor(rand() * 5),
        '手机数码', '电脑办公', '家用电器', '服饰鞋包', '食品饮料'),
    elt(1 + floor(rand() * 3),
        '旗舰系列', '中端系列', '入门系列'),
    concat('138', lpad(floor(rand() * 100000000), 8, '0')),
    if(rand() < 0.8, '1', '0'),
    date_sub(now(), interval floor(rand() * 1000) day)
from nums a, nums b, nums c, nums d, nums e, nums f;


-- ============================================================
-- 第 2 批：翻倍到 200 万
-- 从已有 100 万行里再抓一份，名字加后缀 A 区分
-- ============================================================
insert into tb_sku
    (name, price, num, brand_name, category1_name, category2_name, phone, status, create_time)
select concat(name, 'A'), price, num, brand_name, category1_name, category2_name, phone, status, create_time
from tb_sku;


-- ============================================================
-- 第 3 批：再补 100 万，总数 300 万
-- 名字加后缀 B 区分
-- ============================================================
insert into tb_sku
    (name, price, num, brand_name, category1_name, category2_name, phone, status, create_time)
select concat(name, 'B'), price, num, brand_name, category1_name, category2_name, phone, status, create_time
from tb_sku
limit 1000000;


-- ============================================================
-- 清理辅助表
-- ============================================================
drop table nums;


-- ============================================================
-- 导入后自检
-- ============================================================
select count(*)   as 总行数   from tb_sku;               -- 期望 3000000
select min(id)    as 最小ID   from tb_sku;               -- 期望 1
select max(id)    as 最大ID   from tb_sku;               -- 期望 3000000
select count(distinct brand_name) as 品牌种数 from tb_sku;  -- 期望 10

-- 看数据长什么样
select * from tb_sku limit 5;
select * from tb_sku order by id desc limit 5;


-- ============================================================
-- 检查项：确认没有索引（应该只有 PRIMARY 一行）
-- ============================================================
show index from tb_sku;


-- ============================================================
-- 数据特征速查（出题和验答案时对照用）
-- ============================================================
-- 总数        : 300 万
-- 品牌        : 华为 / 小米 / 苹果 / OPPO / vivo / 荣耀 / 三星 / 魅族 / 一加 / realme（10 种，每种约 30 万）
-- 一级分类    : 手机数码 / 电脑办公 / 家用电器 / 服饰鞋包 / 食品饮料（5 种，每种约 60 万）
-- 二级分类    : 旗舰系列 / 中端系列 / 入门系列（3 种，每种约 100 万）
-- 价格        : 0 ~ 10000，随机分布
-- 状态        : '1' 约 240 万（80%），'0' 约 60 万（20%）
-- phone       : 11 位字符串，以 138 开头（varchar，不是数字！）
-- name        : '商品000000A' 这类格式，带 A/B 后缀的约 200 万
-- ============================================================
