@echo off
set "DEVECO=C:\Program Files\Huawei\DevEco Studio"
set "PATH=%DEVECO%\tools\node;%DEVECO%\jbr\bin;%DEVECO%\tools\hvigor\bin;%DEVECO%\sdk\default\openharmony\toolchains;%PATH%"
set "JAVA_HOME=%DEVECO%\jbr"
set "NODE_HOME=%DEVECO%\tools\node"
cd /d "C:\Users\1\Desktop\Myapp\SubnookHarmony"
call hvigorw --mode module -p product=default -p buildMode=release assembleHap --no-daemon
echo BUILD_EXIT=%ERRORLEVEL%
