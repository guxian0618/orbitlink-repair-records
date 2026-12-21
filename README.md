# OrbitLink 修复记录

这里保存 OrbitLink 使用问题的排查过程、修复脚本和日志证据。

## 2026-12-22：OrbitLink 无法使用（后端服务缺失）

### 现象

- OrbitLink 1.2.9 GUI 可以启动，但一直提示后端服务未就绪。
- GUI 日志反复出现：

  ```text
  后端服务未就绪：OrbitLinkService 可能未运行（被杀软拦截/服务被禁/启动失败），请查看日志或重装
  ```

- `resources\OrbitLink\.grpc-port` 仍写着旧端口 `49678`，但该端口没有监听。

### 根因

Windows 服务 `OrbitLinkService` 已从服务控制管理器中消失：

```text
sc.exe query OrbitLinkService
[SC] EnumQueryServicesStatus:OpenService FAILED 1060:
The specified service does not exist as an installed service.
```

注册表 `HKLM\SYSTEM\CurrentControlSet\Services` 下也没有对应的服务键。
因此 GUI 等待端口文件和 gRPC 服务超时，无法进入可用状态。

排查结果：

- 后端可执行文件 `V2rayNService.exe` 存在且完整。
- 工作区脚本中没有删除 `OrbitLinkService` 的代码。
- Windows Defender 正常启用，没有相关拦截记录。
- 服务最后一次运行记录在 2026-12-03 00:00:51（`.startup.log`），之后何时被移除未能从现有日志确定。

### 修复步骤

1. 以管理员权限运行 OrbitLink 自带的安装入口：

   ```powershell
   & "E:\gitthut\OrbitLink\resources\OrbitLink\V2rayNService.exe" --install-service
   ```

   该命令会执行 `sc stop/delete/create/start`，重新注册 `OrbitLinkService`。
2. 确认服务状态和端口文件：

   ```powershell
   sc.exe query OrbitLinkService
   Get-Content "E:\gitthut\OrbitLink\resources\OrbitLink\.grpc-port"
   ```

3. 重启 OrbitLink GUI。服务启动后会写入新的端口 `56487`，GUI 自动读取并重新连接。

### 验证

- 服务状态：`Running`，启动类型：`Automatic`，账户：`LocalSystem`。
- 新端口：`56487`。
- GUI 日志：

  ```text
  [gRPC] Clients connected to 127.0.0.1:56487
  ✅服务已就绪
  ```

- `sing-box` 进程运行，`singbox_tun` 网卡状态为 `Up`。
- 通过隧道访问 `https://www.google.com/generate_204` 返回 HTTP 204。

### 复现修复

以后如果再次遇到“后端服务未就绪”，可以直接以管理员权限运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "E:\DeepSeekwork\fix_orbitlink_service.ps1"
```

脚本会重装并启动 `OrbitLinkService`，结果写入 `E:\DeepSeekwork\orbitlink_service_fix.log`。

### 附带说明

从已设置 `ELECTRON_RUN_AS_NODE=1` 的环境（例如某些 Electron 宿主或自动化环境）启动 `OrbitLink.exe` 时，程序会以 Node 模式运行并立即退出，日志也不会产生正常的 `[startup]` 记录。修复验证时应先清除该环境变量：

```powershell
Remove-Item Env:ELECTRON_RUN_AS_NODE -ErrorAction SilentlyContinue
```

### 记录文件

- `scripts/fix_orbitlink_service.ps1`：可重复执行的修复脚本。
- `logs/service-repair.log`：2026-12-22 修复执行日志（用户名已脱敏）。
- `logs/orbitlink-gui-2026-12-22.log`：GUI 启动日志（本机用户路径已脱敏）。
