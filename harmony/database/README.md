# 数据库归属

App不创建本地业务库。所有数据经后端API访问服务端MySQL，唯一建表入口为../../web/database/mysql.sql。旧SQL设计和Preferences实现已移除，不能将SQL文件视为客户端已连接数据库。
