# 原始API24配置

这三份配置来自组员的DevEco 6.1.1/API24交付，移除了指向不存在default签名的引用。需要DevEco 6.1.1及SDK24时，将build-profile.json5、oh-package.json5复制到harmony根目录，将hvigor/hvigor-config.json5复制到对应目录。先保存自己的修改；不要覆盖本机签名配置。

当前默认API20配置已在本机编译并启动；此API24变体未在本机验证。不要混用两个工具链配置。SDK路径、证书和签名按各自电脑设置。
