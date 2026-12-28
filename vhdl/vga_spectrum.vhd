library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity vga_spectrum is
    Port (
        clk       : in  STD_LOGIC; -- 100 MHz
        rst       : in  STD_LOGIC;

        spec_we   : in  STD_LOGIC;
        spec_addr : in  STD_LOGIC_VECTOR (8 downto 0);
        spec_din  : in  STD_LOGIC_VECTOR (7 downto 0);

        vga_r     : out STD_LOGIC_VECTOR (3 downto 0);
        vga_g     : out STD_LOGIC_VECTOR (3 downto 0);
        vga_b     : out STD_LOGIC_VECTOR (3 downto 0);
        vga_hs    : out STD_LOGIC;
        vga_vs    : out STD_LOGIC
    );
end vga_spectrum;

architecture Behavioral of vga_spectrum is
  
    constant H_DISPLAY : integer := 640;
    constant H_FP      : integer := 16;
    constant H_SYNC    : integer := 96;
    constant H_BP      : integer := 48;
    constant H_TOTAL   : integer := 800;

    constant V_DISPLAY : integer := 480;
    constant V_FP      : integer := 10;
    constant V_SYNC    : integer := 2;
    constant V_BP      : integer := 33;
    constant V_TOTAL   : integer := 525;

    constant DECAY_STEP : integer := 18; 

    type ram_type is array (0 to 511) of std_logic_vector(7 downto 0);
    signal spec_ram : ram_type := (others => (others => '0'));

    signal clk_div  : unsigned(1 downto 0) := "00";
    signal pix_en   : std_logic := '0';
    signal h_cnt    : integer range 0 to H_TOTAL - 1 := 0;
    signal v_cnt    : integer range 0 to V_TOTAL - 1 := 0;

    signal rd_addr  : unsigned(8 downto 0) := (others => '0');
    signal rd_data  : std_logic_vector(7 downto 0) := (others => '0');
begin

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                clk_div <= "00";
                pix_en  <= '0';
            else
                clk_div <= clk_div + 1;
                if clk_div = "11" then
                    pix_en <= '1';
                else
                    pix_en <= '0';
                end if;
            end if;
        end if;
    end process;


    process(clk)
        variable old_val : integer;
        variable new_val : integer;
        variable dec_val : integer;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                spec_ram <= (others => (others => '0'));
            elsif spec_we = '1' then
                old_val := to_integer(unsigned(spec_ram(to_integer(unsigned(spec_addr)))));
                new_val := to_integer(unsigned(spec_din));
                if old_val > DECAY_STEP then
                    dec_val := old_val - DECAY_STEP;
                else
                    dec_val := 0;
                end if;
                if new_val >= dec_val then
                    spec_ram(to_integer(unsigned(spec_addr))) <= spec_din;
                else
                    spec_ram(to_integer(unsigned(spec_addr))) <= std_logic_vector(to_unsigned(dec_val, 8));
                end if;
            end if;
            rd_data <= spec_ram(to_integer(rd_addr));
        end if;
    end process;


    process(clk)
        variable h_val  : integer;
        variable h_bar  : integer;
        variable y_top  : integer;
        variable in_box : boolean;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                h_cnt  <= 0;
                v_cnt  <= 0;
                vga_hs <= '1';
                vga_vs <= '1';
                vga_r  <= (others => '0');
                vga_g  <= (others => '0');
                vga_b  <= (others => '0');
            elsif pix_en = '1' then

                if h_cnt = H_TOTAL - 1 then
                    h_cnt <= 0;
                    if v_cnt = V_TOTAL - 1 then
                        v_cnt <= 0;
                    else
                        v_cnt <= v_cnt + 1;
                    end if;
                else
                    h_cnt <= h_cnt + 1;
                end if;


                if (h_cnt >= H_DISPLAY + H_FP) and (h_cnt < H_DISPLAY + H_FP + H_SYNC) then
                    vga_hs <= '0';
                else
                    vga_hs <= '1';
                end if;

                if (v_cnt >= V_DISPLAY + V_FP) and (v_cnt < V_DISPLAY + V_FP + V_SYNC) then
                    vga_vs <= '0';
                else
                    vga_vs <= '1';
                end if;


                if (h_cnt >= 63) and (h_cnt <= 574) then
                    rd_addr <= to_unsigned(h_cnt - 63, 9);
                else
                    rd_addr <= (others => '0');
                end if;


                if (h_cnt < H_DISPLAY) and (v_cnt < V_DISPLAY) then
                    in_box := (h_cnt >= 64) and (h_cnt <= 575) and (v_cnt >= 56) and (v_cnt <= 440);
                    if not in_box then
                        vga_r <= "0000"; vga_g <= "0000"; vga_b <= "0000";
                    elsif (h_cnt = 64) or (h_cnt = 575) or (v_cnt = 56) or (v_cnt = 440) then
     
                        vga_r <= "1010"; vga_g <= "1010"; vga_b <= "1010";
                    else
                        h_val := to_integer(unsigned(rd_data));
                        h_bar := h_val + (h_val / 2);
                        if h_bar > 380 then
                            h_bar := 380;
                        end if;
                        y_top := 440 - h_bar;

                        if (v_cnt >= y_top) and (v_cnt < 440) then
                       
                            if h_bar >= 270 then
                                vga_r <= "1111"; vga_g <= "0010"; vga_b <= "0000"; 
                            elsif h_bar >= 150 then
                                vga_r <= "1111"; vga_g <= "1110"; vga_b <= "0000";
                            else
                                vga_r <= "0000"; vga_g <= "1111"; vga_b <= "0010"; 
                            end if;
                        elsif (((h_cnt - 64) mod 64) = 0) or (((440 - v_cnt) mod 64) = 0) then
                           
                            vga_r <= "0011"; vga_g <= "0011"; vga_b <= "0011";
                        else
                            vga_r <= "0000"; vga_g <= "0000"; vga_b <= "0000";
                        end if;
                    end if;
                else
              
                    vga_r <= "0000"; vga_g <= "0000"; vga_b <= "0000";
                end if;
            end if;
        end if;
    end process;
end Behavioral;