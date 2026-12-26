"""第 12 题：同一句 SQL 在"无索引"和"有索引"下的耗时对比。

跑法：
    & "E:\\python练习（2025pycharm）\\.venv\\Scripts\\python.exe" "E:\\豆包文件\\数据库练习\\10_索引计时.py"

它会自己：删掉旧索引 -> 测无索引 -> 建索引 -> 测有索引 -> 打印提速倍数。
"""
import time

import mysql.connector

DB = dict(
    host="127.0.0.1",
    port=3306,
    user="root",
    password="123456",
    database="practice_big",
    charset="utf8mb4",
    autocommit=True,          # DDL 需要，否则 create/drop 不生效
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
