module trigger(
    input  clk,
    input  btn,
    output pulse
);
    reg btn_d1, btn_d2;

    always @(posedge clk) begin
        btn_d1 <= btn;
        btn_d2 <= btn_d1;
    end

    assign pulse = btn_d1 & ~btn_d2; // 상승 에지(누르는 순간) 검출
endmodule