import { SuiClient, getFullnodeUrl } from "@mysten/sui/client";
import { Ed25519Keypair } from "@mysten/sui/keypairs/ed25519";
import { fromHEX } from "@mysten/sui/utils";
import { bech32 } from "@scure/base";
import * as dotenv from "dotenv";

dotenv.config();

async function main() {
  try {
    const RPC_URL = process.env.RPC_URL || getFullnodeUrl("devnet");
    const PACKAGE_ID = process.env.PACKAGE_ID!;
    let PRIVATE_KEY = process.env.PRIVATE_KEY!;

    console.log("RPC_URL:", RPC_URL);
    console.log("PACKAGE_ID:", PACKAGE_ID);

    // ✅ Nếu PRIVATE_KEY là dạng 0x... thì tự động chuyển sang suiprivkey...
    if (!PRIVATE_KEY.startsWith("suiprivkey")) {
      const secretKey = fromHEX(PRIVATE_KEY.replace(/^0x/, ""));
      const bech32Data = new Uint8Array([0, ...secretKey]); // 0 = schema Ed25519
      const words = bech32.toWords(bech32Data);
      PRIVATE_KEY = bech32.encode("suiprivkey", words);
      console.log("⚠️ Đã tự động chuyển PRIVATE_KEY sang dạng Sui:", PRIVATE_KEY);
    }

    // ✅ Giải mã suiprivkey để lấy keypair
    const { words } = bech32.decode(PRIVATE_KEY as `${string}1${string}`);
    const bytes = new Uint8Array(bech32.fromWords(words));
    const secretKey = bytes.slice(1); // Bỏ byte schema đầu tiên (0)
    const keypair = Ed25519Keypair.fromSecretKey(secretKey);
    const address = keypair.getPublicKey().toSuiAddress();

    console.log("👛 Wallet address:", address);
    // ✅ Kết nối tới mạng
    const client = new SuiClient({ url: RPC_URL });
    // ✅ Lấy balance
    const balance = await client.getBalance({ owner: address });
    console.log("💰 SUI balance:", Number(balance.totalBalance) / 1_000_000_000, "SUI");
    console.log("✅ Kết nối thành công!");
  } catch (err) {
    console.error("❌ Lỗi:", err);
  }
}

main();
