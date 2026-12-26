"""商品查询索引优化计时脚本。

对同一句 SQL 分别在无索引 / 有索引时各跑 20 次取平均，
输出平均耗时与提速倍数。

运行：
    pip install mysql-connector-python
    set MYSQL_PASSWORD=你的数据库密码
    python benchmark.py
"""
import os
import time

import mysql.connector

DB = dict(
    host="127.0.0.1",
    port=3306,
    user="root",
    password=os.getenv("MYSQL_PASSWORD", ""),
    database="practice_big",
    charset="utf8mb4",
    autoCommit=True,
)

SQL = "select * from tb_sku where name = '商品000000'"


def get_conn():
    return mysql.connector.connect(**DB)


def measure(conn, sql, times=20):
    """同一句 SQL 跑 times 次，返回平均耗时（秒）。"""
    cur = conn.cursor()
    cur.execute(sql)
    cur.fetchall()            # 预热：排除首次建连/首次读盘的开销
    start = time.perf_counter()
    for _ in range(times):
        cur.execute(sql)
        cur.fetchall()        # 必须 fetch，否则只是"发命令"，没等结果回来
    cost = (time.perf_counter() - start) / times
    cur.close()
    return cost


def main():
    conn = get_conn()
    cur = conn.cursor()

    # 1) 清理旧索引（名字可能是 idx_name 或 index_name）
    for idx in ("idx_name", "index_name"):
        try:
            cur.execute(f"drop index {idx} on tb_sku")
            print(f"已删除旧索引 {idx}")
        except mysql.connector.Error:
            pass

    # 2) 无索引
    print("测无索引...")
    t_no = measure(conn, SQL)
    print(f"无索引：{t_no * 1000:.2f} 毫秒")

    # 3) 建索引
    print("建索引中（约 12 秒）...")
    cur.execute("create index idx_name on tb_sku(name)")
    print("索引建好")

    # 4) 有索引
    print("测有索引...")
    t_yes = measure(conn, SQL)
    print(f"有索引：{t_yes * 1000:.2f} 毫秒")

    print(f"提速 {t_no / t_yes:.0f} 倍")

    cur.close()
    conn.close()


if __name__ == "__main__":
    main()
