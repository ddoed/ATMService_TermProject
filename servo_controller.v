module servo_controller(
    input clk,      // 50MHz Clock
    input rst,
    output reg pwm_out, // 서보 PWM 신호
    output reg win_zone // 90~100도 사이일 때 High
);
    // 20ms 주기 (50MHz 기준 1,000,000 클럭)
    localparam PERIOD = 1000000;
    // 0도(0.5ms = 25,000) ~ 180도(2.5ms = 125,000)
    localparam MIN_WIDTH = 25000;
    localparam MAX_WIDTH = 125000;

    reg [19:0] cnt;
    reg [19:0] duty;
    reg dir; // 0: 증가, 1: 감소
    reg [15:0] speed_div;

    // 현재 각도 계산 (0~180도)
    // 계산식: (duty - MIN) * 180 / (MAX - MIN)
    // Verilog 정수 연산을 위해 순서 조정
    wire [31:0] angle_calc = (duty - MIN_WIDTH) * 180;
    wire [31:0] angle_div  = (MAX_WIDTH - MIN_WIDTH);
    wire [7:0]  angle      = angle_calc / angle_div;

    // 90도 ~ 100도 구간 판별
    always @(*) begin
        if (angle >= 90 && angle <= 100) win_zone = 1'b1;
        else win_zone = 1'b0;
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            cnt <= 0;
            duty <= MIN_WIDTH;
            dir <= 0;
            pwm_out <= 0;
            speed_div <= 0;
        end else begin
            // 1. PWM 신호 생성
            cnt <= cnt + 1;
            if (cnt >= PERIOD) cnt <= 0;

            if (cnt < duty) pwm_out <= 1;
            else pwm_out <= 0;

            // 2. 서보 모터 움직임 (속도 조절)
            speed_div <= speed_div + 1;
            if (speed_div == 20000) begin // 속도 조절 파라미터
                speed_div <= 0;
                if (dir == 0) begin // 각도 증가
                    if (duty < MAX_WIDTH) duty <= duty + 50;
                    else dir <= 1;
                end else begin // 각도 감소
                    if (duty > MIN_WIDTH) duty <= duty - 50;
                    else dir <= 0;
                end
            end
        end
    end
endmodule