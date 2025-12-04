module bgm_player(
    input clk,          // 50MHz Clock
    input rst,
    output reg sound_out
);

    // ==========================================
    // 1. 주파수 정의 (50MHz / (Hz * 2))
    // ==========================================
    localparam REST = 0;
    // 3옥타브
    localparam DO3  = 191113; // 130.81
    localparam RE3  = 170262; // 146.83
    localparam RE3S = 160706; // 155.56
    localparam MI3  = 151686; // 164.81
    localparam FA3  = 143173; // 174.61
    localparam SO3  = 127552; // 196.00
    localparam RA3  = 113636; // 220.00
    localparam SI3  = 101238; // 246.94
    
    // 4옥타브
    localparam DO4  = 95556;  // 261.63
    localparam DO4S = 90193;  // 277.18
    localparam RE4  = 85131;  // 293.67
    localparam RE4S = 80353;  // 311.13
    localparam MI4  = 75843;  // 329.63
    localparam FA4  = 71586;  // 349.23
    localparam FA4S = 67568;  // 370.00
    localparam SO4  = 63776;  // 392.00
    localparam RA4  = 56818;  // 440.00
    localparam RA4S = 53629;  // 466.16
    localparam SI4  = 50619;  // 493.88

    // 5옥타브
    localparam DO5  = 47778;  // 523.25
    localparam DO5S = 45096;  // 554.37
    localparam RE5  = 42565;  // 587.33
    localparam MI5  = 37921;  // 659.26
    localparam FA5  = 35793;  // 698.46

    // 특수음 (마지막 화음 평균값)
    localparam END_NOTE = 89596; // (RE4S + SI3) / 2

    // ==========================================
    // 2. 박자 정의 (50MHz 클럭 카운트)
    // ==========================================
    // Part 1 Tempo
    localparam P1_R8  = 8000000;  // 0.160s
    localparam P1_R4  = 15950000; // 0.319s
    localparam P1_R2  = 31900000; // 0.638s
    localparam P1_R   = 63850000; // 1.277s
    
    // Part 2 Tempo (Faster/Different)
    localparam P2_R16 = 5650000;  // 0.113s
    localparam P2_R8  = 11300000; // 0.226s
    localparam P2_R4  = 22550000; // 0.451s
    localparam P2_R2  = 45100000; // 0.902s
    localparam P2_R   = 90250000; // 1.805s
    
    // Fixed Delays
    localparam D_015  = 7500000;  // 0.150s

    reg [31:0] beat_cnt;
    reg [6:0]  note_idx; // 악보가 길어서 7비트 필요 (0~127)
    reg [31:0] duration;
    reg [19:0] tone;

    // ==========================================
    // 3. 악보 시퀀서 (Sequence Logic)
    // ==========================================
    always @(*) begin
        case(note_idx)
            // --- [PART 1] Intro Riff 1 ---
            0: begin tone=RE4; duration=P1_R8; end
            1: begin tone=RE4; duration=P1_R8; end
            2: begin tone=RA4; duration=P1_R4; end
            3: begin tone=RE4; duration=P1_R8; end
            4: begin tone=RE4; duration=P1_R8; end
            5: begin tone=RA4S; duration=P1_R4; end
            
            // Intro Riff 2
            6: begin tone=RE4; duration=P1_R8; end
            7: begin tone=RE4; duration=P1_R8; end
            8: begin tone=RA4; duration=P1_R4; end
            9: begin tone=RE4; duration=P1_R8; end
            10:begin tone=RE4; duration=P1_R8; end
            11:begin tone=DO4S; duration=P1_R4; end

            // Intro Riff 3
            12:begin tone=RE4; duration=P1_R8; end
            13:begin tone=RE4; duration=P1_R8; end
            14:begin tone=RA4; duration=P1_R4; end
            15:begin tone=RE4; duration=P1_R8; end
            16:begin tone=RE4; duration=P1_R8; end
            17:begin tone=DO5S; duration=P1_R4; end

            // Bridge (Long notes)
            18:begin tone=RA4; duration=P1_R2; end
            19:begin tone=RA3; duration=P1_R2; end
            20:begin tone=FA4; duration=P1_R2; end
            21:begin tone=FA3; duration=P1_R2; end

            // Intro Riff 1 (Repeat)
            22:begin tone=RE4; duration=P1_R8; end
            23:begin tone=RE4; duration=P1_R8; end
            24:begin tone=RA4; duration=P1_R4; end
            25:begin tone=RE4; duration=P1_R8; end
            26:begin tone=RE4; duration=P1_R8; end
            27:begin tone=RA4S; duration=P1_R4; end

            // Intro Riff 2 (Repeat)
            28:begin tone=RE4; duration=P1_R8; end
            29:begin tone=RE4; duration=P1_R8; end
            30:begin tone=RA4; duration=P1_R4; end
            31:begin tone=RE4; duration=P1_R8; end
            32:begin tone=RE4; duration=P1_R8; end
            33:begin tone=DO5S; duration=P1_R4; end

            // Transition
            34:begin tone=RE5; duration=P1_R; end
            35:begin tone=RE5; duration=D_015; end // 0.15s
            36:begin tone=REST; duration=D_015 + P1_R2; end // Delay

            // --- [PART 2] Fast Melody ---
            37:begin tone=SO3; duration=P2_R16; end
            38:begin tone=SI3; duration=P2_R16; end
            39:begin tone=RE4; duration=P2_R16; end
            40:begin tone=FA4S; duration=P2_R16; end
            
            41:begin tone=SO4; duration=P2_R8; end
            42:begin tone=REST; duration=P2_R8; end // delay
            43:begin tone=SO4; duration=P2_R8; end
            44:begin tone=REST; duration=P2_R8 + P2_R8; end // delay x2
            
            45:begin tone=SO4; duration=P2_R16; end
            46:begin tone=SO4; duration=P2_R16; end
            47:begin tone=SO4; duration=P2_R8; end
            48:begin tone=REST; duration=P2_R8; end // delay

            49:begin tone=SO4; duration=P2_R8; end
            50:begin tone=REST; duration=P2_R8; end
            51:begin tone=SO4; duration=P2_R8; end
            52:begin tone=REST; duration=P2_R8; end

            // Rapid So4 sequence (0.150s each)
            53:begin tone=SO4; duration=D_015; end
            54:begin tone=SO4; duration=D_015; end
            55:begin tone=SO4; duration=D_015; end
            56:begin tone=SO4; duration=D_015; end
            57:begin tone=SO4; duration=D_015; end
            58:begin tone=SO4; duration=D_015; end

            // Ending Run
            59:begin tone=SO4; duration=P2_R4; end
            60:begin tone=SI4; duration=P2_R8; end
            61:begin tone=RE5; duration=P2_R2; end

            62:begin tone=DO4; duration=P2_R4; end
            63:begin tone=FA4; duration=P2_R8; end
            64:begin tone=FA5; duration=P2_R4; end
            65:begin tone=DO4; duration=P2_R4; end
            66:begin tone=MI5; duration=P2_R16; end
            67:begin tone=RE5; duration=P2_R16; end

            68:begin tone=RE5; duration=P2_R2; end
            69:begin tone=FA4; duration=P2_R4; end
            70:begin tone=MI4; duration=P2_R16; end
            71:begin tone=RE4S; duration=P2_R16; end
            
            72:begin tone=END_NOTE; duration=P2_R2; end
            73:begin tone=REST; duration=P2_R; end // 잠시 쉬고 반복

            default: begin tone=REST; duration=P1_R8; end
        endcase
    end

    // ==========================================
    // 4. 재생 로직 (타이밍 제어)
    // ==========================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            beat_cnt <= 0;
            note_idx <= 0;
        end else begin
            if (beat_cnt >= duration) begin
                beat_cnt <= 0;
                if (note_idx == 73) note_idx <= 0; // 루프
                else note_idx <= note_idx + 1;
            end else begin
                beat_cnt <= beat_cnt + 1;
            end
        end
    end

    // ==========================================
    // 5. 소리 생성 (PWM + Articulation)
    // ==========================================
    reg [19:0] freq_cnt;
    
    // [중요] 음이 뭉개지지 않게 끝부분 10ms 정도를 살짝 끊어줌 (Staccato 효과)
    wire sound_en = (beat_cnt < (duration - 500000)); 

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            freq_cnt <= 0;
            sound_out <= 0;
        end else begin
            if (tone == REST || !sound_en) begin
                sound_out <= 0;
                freq_cnt <= 0;
            end else begin
                if (freq_cnt >= tone) begin
                    freq_cnt <= 0;
                    sound_out <= ~sound_out;
                end else begin
                    freq_cnt <= freq_cnt + 1;
                end
            end
        end
    end

endmodule