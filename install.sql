CREATE TABLE IF NOT EXISTS `z_storages` (
    `unit_id` VARCHAR(50) NOT NULL,
    `owner` VARCHAR(50) DEFAULT NULL,
    `owner_name` VARCHAR(100) DEFAULT NULL,
    `rent_expires` BIGINT DEFAULT NULL,
    `keys` LONGTEXT DEFAULT '[]',
    `is_locked` TINYINT(1) DEFAULT 1,
    PRIMARY KEY (`unit_id`),
    INDEX `idx_owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
