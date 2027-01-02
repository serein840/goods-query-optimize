# 商品查询性能优化（MySQL 索引实战）

在 300 万行商品表上，把「品牌 + 价格区间」查询从全表扫描优化到索引范围扫描，并解决深分页越翻越慢的问题。

## 环境

- MySQL 8.0
- Python 3.10+
- mysql-connector-python

## 快速开始

### 1. 导入造数 SQL（建库 + 300 万行数据）

```bash
mysql -uroot -p --default-character-set=utf8mb4 < schema.sql
```

> 导入约需 3~8 分钟，期间没有输出是正常的；数据占 500MB~1GB。该 SQL 只建主键 `id`，二级索引留给自己练。

### 2. 安装依赖

```bash
pip install -r requirements.txt
```

### 3. 设置数据库密码（不写进代码）

```bash
set MYSQL_PASSWORD=你的数据库密码
```

### 4. 跑计时对比脚本

```bash
python benchmark.py
```

脚本会先测无索引耗时，再建 `name` 单列索引，再测有索引耗时，最后输出提速倍数。

## 优化前后

| 场景 | 优化前 | 优化后 |
|---|---|---|
| 品牌 + 价格区间查询 | 全表扫描 type=ALL | 联合索引 (brand_name, price)，type=range |
| 深分页 limit 2000000,10 | 约 2.57 秒 | where id > ? limit 10，约 0.13 毫秒 |

## 实测（预热 1 次 + 20 次取平均）

对 `name` 字段的等值查询（`where name = '商品000000'`）：

- 无索引：4805 ms
- 建 `name` 单列索引后：0.30 ms
- 提速约 1.6 万倍

> 说明：`benchmark.py` 只脚本化了 `name` 单列索引的对比；联合索引与深分页在 MySQL 命令行手动验证，SQL 与实测结果见 `benchmark.sql`。

## 联合索引与最左前缀

另针对「品牌 + 价格区间」查询，建 `(brand_name, price)` 联合索引，`explain` 的 `type` 由 `ALL` 降为 `range`，扫描行数从 290 万降到估算 5.7 万。

列顺序按最左前缀原则：等值列 `brand_name` 在前，范围列 `price` 在后。

## 索引失效的 5 种情况

1. 左模糊 `like '%xx'`
2. 隐式类型转换（varchar 列传数字）
3. 索引列上做运算 `where id + 1 = 100`
4. 索引列上套函数 `where upper(name) = 'A'`
5. 联合索引跳过最左列

## 文件清单

- `schema.sql` — 建库建表并生成 300 万行练习数据（只含主键）
- `benchmark.py` — 计时脚本，无索引 / 有索引各跑 20 次取平均
- `benchmark.sql` — 命令行手动验证记录：联合索引、深分页、索引失效的 SQL 与实测结果
- `requirements.txt` — Python 依赖
