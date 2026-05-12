use RikkeiClinic_DB;

DELIMITER //

CREATE PROCEDURE PayHospitalFee(IN p_patient_id INT, IN p_amount DECIMAL(18,2))
BEGIN
    -- Bước 1: Trừ tiền trong ví
    UPDATE Wallets SET balance = balance - p_amount WHERE patient_id = p_patient_id;

    -- Giả lập sự cố hệ thống bất ngờ xảy ra tại đây (Cúp điện, rớt mạng...)
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Hệ thống gặp sự cố mạng đột ngột!';

    -- Bước 2: Giảm trừ công nợ (Lệnh này không kịp chạy)
    UPDATE Patient_Invoices SET total_due = total_due - p_amount WHERE patient_id = p_patient_id;
END //

DELIMITER ;


call PayHospitalFee ('1', 36000000);

select * from Wallets ;
select * from Patient_Invoices ;

-- giao dịch ko theo nguyên tắc có tất cả hoặc ko có gì nên sẽ có sự cố "tiền trừ mà nợ không giảm" 
-- đây vi phạm tính nguyên tử tại khi lỗi mạng thì thay vì rollback để trở lại tát cả trạng thái ban đầu thì lại cứ thế tiếp tục nên sai 

-- xoá 
drop procedure PayHospitalFee;

-- tạo lại
DELIMITER //

CREATE PROCEDURE PayHospitalFee(
	IN p_patient_id INT, 
    IN p_amount DECIMAL(18,2)
)
BEGIN
	-- định nghĩa biến tạm
	declare v_amount DECIMAL(18,2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION 
	BEGIN
    -- thu hồi trở lại ban đầu 
    ROLLBACK; 
    SIGNAL SQLSTATE '49000' SET MESSAGE_TEXT = 'Lỗi: Hệ thống gặp sự cố mạng đột ngột!';
	END;
    
    -- lấy dữ liệu ở bảng 
    select blance into v_amount from Wallets  
    where patient_id = p_patient_id;
	
-- kiểm tra 
    if v_amount >= p_amount then
		START TRANSACTION;
		UPDATE Wallets 
        SET balance = balance - p_amount
        WHERE patient_id = p_patient_id;
        
		UPDATE Patient_Invoices 
        SET total_due = total_due - p_amount 
        WHERE patient_id = p_patient_id;
        commit;
	else
		SIGNAL SQLSTATE '53000' SET MESSAGE_TEXT = 'Lỗi: không đủ tiền thanh toán';
	end if;
END //

DELIMITER ;