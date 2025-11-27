module number_to_ascii_8digit(
    input  [31:0] num,
    output [63:0] out // 8글자 (Char 8개)
);
    reg [31:0] t;
    reg [3:0] d[7:0]; // 자리수 d0~d7
    integer i;

    always @(*) begin
        t = num;
        // 1의 자리부터 10000000의 자리까지 분리
        for(i=0; i<8; i=i+1) begin
            d[i] = t % 10;
            t = t / 10;
        end
    end

    // ASCII 변환 ('0' = 48 (0x30)) 및 상위자리(d7)부터 배치
    assign out = {
        (d[7] + 8'd48), (d[6] + 8'd48), (d[5] + 8'd48), (d[4] + 8'd48),
        (d[3] + 8'd48), (d[2] + 8'd48), (d[1] + 8'd48), (d[0] + 8'd48)
    };
endmodule