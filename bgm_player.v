module bgm_player(
    input clk,
    input rst,
    input [1:0] song_sel, // [추가] 0~3번 곡 선택
    output reg sound_out
);
    localparam REST=0;
    // 음계 정의
    localparam C4=95557, D4=85131, E4=75844, F4=71582, G4=63776, A4=56818, B4=50607, C5=47801;
    // 박자 정의
    localparam T_FAST = 5000000;  // 0.1초
    localparam T_MED  = 12500000; // 0.25초
    
    reg [31:0] beat_cnt;
    reg [7:0]  note_idx; 
    reg [19:0] cur_tone;
    reg [31:0] duration;
    reg [7:0]  max_idx; // 각 노래의 끝 지점

    // =============================================================
    // 노래 선택 로직 (Song Select)
    // =============================================================
    always @(*) begin
        case(song_sel)
            // -----------------------------------------------------
            // [곡 0] 입금 모드: 차분한 3화음 반복
            // -----------------------------------------------------
            2'd0: begin
                max_idx = 3; // 0~3 (총 4개)
                duration = T_MED * 2; // 느긋하게
                case(note_idx)
                    0: cur_tone = C4; 
                    1: cur_tone = E4; 
                    2: cur_tone = G4; 
                    3: cur_tone = REST;
                    default: cur_tone = REST;
                endcase
            end

            // -----------------------------------------------------
            // [곡 1] 출금 모드: 약간 긴장되는 하행 진행
            // -----------------------------------------------------
            2'd1: begin
                max_idx = 7;
                duration = T_MED;
                case(note_idx)
                    0: cur_tone = B4; 1: cur_tone = A4; 
                    2: cur_tone = G4; 3: cur_tone = F4;
                    4: cur_tone = E4; 5: cur_tone = D4; 
                    6: cur_tone = C4; 7: cur_tone = REST;
                    default: cur_tone = REST;
                endcase
            end

            // -----------------------------------------------------
            // [곡 2] 이체 모드: 빠른 디지털 느낌
            // -----------------------------------------------------
            2'd2: begin
                max_idx = 5;
                duration = T_FAST; // 빠르게
                case(note_idx)
                    0: cur_tone = C5; 1: cur_tone = G4; 
                    2: cur_tone = C5; 3: cur_tone = G4;
                    4: cur_tone = C5; 5: cur_tone = REST;
                    default: cur_tone = REST;
                endcase
            end

            // -----------------------------------------------------
            // [곡 3] 돈벌기 모드: Wii Shop Channel (짧은 루프)
            // -----------------------------------------------------
            2'd3: begin
                max_idx = 15;
                duration = 4000000; // 경쾌하게
                case(note_idx)
                    0: cur_tone = C4; 1: cur_tone = REST;
                    2: cur_tone = F4; 3: cur_tone = REST;
                    4: cur_tone = C5; 5: cur_tone = A4;
                    6: cur_tone = REST; 7: cur_tone = C4;
                    8: cur_tone = REST; 9: cur_tone = A4;
                    10:cur_tone = G4; 11:cur_tone = REST;
                    12:cur_tone = A4; 13:cur_tone = REST;
                    14:cur_tone = F4; 15:cur_tone = G4;
                    default: cur_tone = REST;
                endcase
            end
        endcase
    end

    // 타이밍 및 인덱스 제어
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            beat_cnt <= 0;
            note_idx <= 0;
        end else begin
            if (beat_cnt >= duration) begin
                beat_cnt <= 0;
                // 노래마다 길이가 다르므로 max_idx를 사용해 초기화
                if (note_idx >= max_idx) note_idx <= 0; 
                else note_idx <= note_idx + 1;
            end else begin
                beat_cnt <= beat_cnt + 1;
            end
        end
    end

    // 소리 출력
    reg [19:0] freq_cnt;
    wire sound_en = (beat_cnt < (duration - 1000000)); 
    always @(posedge clk or posedge rst) begin
        if (rst) begin freq_cnt <= 0; sound_out <= 0; end
        else if (cur_tone == REST || !sound_en) begin sound_out <= 0; freq_cnt <= 0; end
        else begin
            if (freq_cnt >= cur_tone) begin freq_cnt <= 0; sound_out <= ~sound_out; end
            else freq_cnt <= freq_cnt + 1;
        end
    end
endmodule