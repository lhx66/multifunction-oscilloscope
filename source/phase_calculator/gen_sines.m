% gen_sines.m
% 生成两路 5 MHz 正弦采样数据（采样率 65 MHz），相位差 58°
% 输出 data1.txt 和 data2.txt，每行一个带符号的十进制整数（12-bit）

fs = 65e6;        % 采样率 (Hz)
f  = 5e4;         % 信号频率 (Hz)
phase_deg = -147;   % 相位差 (degrees)
N = 200000;        % 采样点数 (可按需修改)

% 12-bit signed range [-2048, 2047], 保守使用 90% 的最大振幅
max12 = 2047;
amp = 0.90 * max12;

t = (0:N-1) / fs;
phi = phase_deg * pi/180;

x1 = amp * sin(2*pi*f*t);         % channel 1
x2 = amp * sin(2*pi*f*t + phi);   % channel 2 (相位偏移)

% 四舍五入并裁剪到 12-bit 有符号范围（-2048..2047）
y1 = round(x1);
y2 = round(x2);
y1(y1 >  2047) = 2047;
y1(y1 < -2048) = -2048;
y2(y2 >  2047) = 2047;
y2(y2 < -2048) = -2048;

% 写文件（每行一个十进制整数）
fid1 = fopen("C:\Users\lhx\Desktop\lan_osc\doc\data1.txt",'w');
fid2 = fopen('C:\Users\lhx\Desktop\lan_osc\doc\data2.txt','w');
if fid1 == -1 || fid2 == -1
    error('Cannot open output files for writing.');
end
for k=1:N
    fprintf(fid1, '%d\n', int32(y1(k)));
    fprintf(fid2, '%d\n', int32(y2(k)));
end
fclose(fid1);
fclose(fid2);

fprintf('Wrote %d samples to data1.txt and data2.txt\n', N);
